import SwiftUI
import Testing
@_spi(Testing) @testable import SwiftUIIntents

// MARK: - Fixtures

private struct CleanupIntent: CancellableIntent {
    let entered: TestEvents<Void>
    let reasons: TestEvents<IntentCancellationReason>
    let gate: TestGate

    func perform(context: Context) async throws -> String {
        try await withIntentCancellationHandler {
            // Cancellation now targets an installed handler, not just a
            // loading state announced by the executor before perform starts.
            entered.send(())
            try await gate.wait()
            return "never"
        } onCancel: { [reasons] reason in
            reasons.send(reason)
        }
    }
}

private struct ReportingIntent: ProgressReportingIntent {
    let progress = Progress(totalUnitCount: 10)

    func perform(context: Context) async throws -> String {
        progress.completedUnitCount = 10
        return "reported"
    }
}

@MainActor
private func makeContext() -> IntentContextContainer {
    IntentContextContainer(environment: EnvironmentValues())
}

// MARK: - Handle, phases and cancellation

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct HandleAndPhaseTests {
    @Test("A handle that never ran cancels nothing")
    func idleHandleIsInert() {
        let handle = IntentHandle<ProbeIntent>()
        handle.cancel()
    }

    @Test("A run moves through running to finished and reports its value")
    func phasesOfASuccessfulRun() async {
        let probe = RunProbe()
        let executor = IntentExecutor<String>()
        await executor.perform(ProbeIntent(probe: probe, label: "ok"), context: makeContext())

        #expect(executor.phase == .finished)
        let phases = executor.events.compactMap { event -> IntentPhase? in
            if case .phase(let phase) = event.kind { return phase } else { return nil }
        }
        #expect(phases == [.running, .finished])
        let values = executor.events.compactMap { event -> String? in
            if case .value(let value) = event.kind { return value as? String } else { return nil }
        }
        #expect(values == ["ok"])
    }

    @Test("A handle cancels the run in flight and the phase is cancelled, not failed")
    func handleCancelsRun() async throws {
        let probe = RunProbe()
        let executor = IntentExecutor<String>()
        let handle = IntentHandle<ProbeIntent>()
        let gate = TestGate()
        defer { gate.open() }

        let task = Task { @MainActor in
            await executor.perform(
                ProbeIntent(probe: probe, label: "in flight", gate: gate), context: makeContext(), handle: handle
            )
        }
        try #require(await probe.starts.next() == "in flight")
        #expect(executor.phase == .running)

        handle.cancel()
        try #require(await probe.cancellations.next() == "in flight")
        await task.value

        #expect(executor.phase == .cancelled)
        #expect(executor.state.error == nil)
        #expect(probe.finished.isEmpty)
    }

    @Test("The cancellation reason is user-cancelled for a handle and view-disappeared otherwise")
    func cancellationReasons() async throws {
        let reasons = TestEvents<IntentCancellationReason>()
        let handle = IntentHandle<CleanupIntent>()
        let executor = IntentExecutor<String>()
        let first = CleanupIntent(entered: TestEvents(), reasons: reasons, gate: TestGate())
        let second = CleanupIntent(entered: TestEvents(), reasons: reasons, gate: TestGate())
        defer {
            first.gate.open()
            second.gate.open()
        }

        let byHandle = Task { @MainActor in
            await executor.perform(first, context: makeContext(), handle: handle)
        }
        try #require(await first.entered.next() != nil)
        #expect(executor.phase == .running)
        handle.cancel()
        let firstReason = try #require(await reasons.next())
        await byHandle.value
        #expect(executor.phase == .cancelled)

        let other = IntentExecutor<String>()
        let byView = Task { @MainActor in
            await other.perform(second, context: makeContext())
        }
        try #require(await second.entered.next() != nil)
        #expect(other.phase == .running)
        byView.cancel()
        let secondReason = try #require(await reasons.next())
        await byView.value
        #expect(other.phase == .cancelled)

        // Both cancellation handlers are synchronous, and both runs joined.
        // Drain what was buffered so duplicate cancellation reports also fail.
        reasons.finish()
        #expect(await reasons.next() == nil)
        #expect([firstReason, secondReason] == [.userCancelled, .viewDisappeared])
    }

    @Test("A progress-reporting intent hands over its Progress object")
    func progressEvent() async {
        let executor = IntentExecutor<String>()
        let intent = ReportingIntent()
        await executor.perform(intent, context: makeContext())

        let progress = executor.events.compactMap { event -> Progress? in
            if case .progress(let progress) = event.kind { return progress } else { return nil }
        }
        #expect(progress.count == 1)
        #expect(progress.first === intent.progress)
    }
}

// MARK: - Long-running intents

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct LongRunningTests {
    @Test("A plain intent is cancelled with the task that runs it")
    func plainIntentIsCancelled() async throws {
        let probe = RunProbe()
        let executor = IntentExecutor<String>()
        let gate = TestGate()
        defer { gate.open() }

        let task = Task { @MainActor in
            await executor.perform(ProbeIntent(probe: probe, label: "plain", gate: gate), context: makeContext())
        }
        try #require(await probe.starts.next() == "plain")
        #expect(probe.started == ["plain"])
        task.cancel()
        try #require(await probe.cancellations.next() == "plain")
        await task.value

        #expect(probe.finished.isEmpty)
        #expect(executor.phase == .cancelled)
    }

    @Test("A long-running intent finishes after the task that runs it is cancelled")
    func longRunningSurvives() async throws {
        let probe = RunProbe()
        let gate = TestGate()
        defer { gate.open() }
        let intent = ProbeLongIntent(probe: probe, label: "long", gate: gate)
        let executor = IntentExecutor<String>()
        let task = Task { @MainActor in
            await executor.perform(intent, context: makeContext())
        }
        try #require(await probe.starts.next() == "long")
        #expect(probe.started == ["long"])
        #expect(LongRunningIntentRegistry.shared.activeIdentifiers.contains(intent.identifier))

        task.cancel()
        gate.open()
        await task.value

        #expect(probe.finished == ["long"])
        #expect(executor.phase == .finished)
        #expect(!LongRunningIntentRegistry.shared.activeIdentifiers.contains(intent.identifier))
    }

    @Test("A handle still cancels a long-running intent")
    func handleCancelsLongRunning() async throws {
        let probe = RunProbe()
        let executor = IntentExecutor<String>()
        let handle = IntentHandle<ProbeLongIntent>()
        let gate = TestGate()
        defer { gate.open() }

        let task = Task { @MainActor in
            await executor.perform(
                ProbeLongIntent(probe: probe, label: "long", gate: gate), context: makeContext(), handle: handle
            )
        }
        try #require(await probe.starts.next() == "long")
        #expect(probe.started == ["long"])
        task.cancel()      // the view goes away: the run is not cancelled
        handle.cancel()    // the user cancels: it is
        try #require(await probe.cancellations.next() == "long")
        await task.value

        #expect(probe.finished.isEmpty)
        #expect(executor.phase == .cancelled)
    }
}

// MARK: - Re-entry policies

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ReentryPolicyTests {
    @Test("ignore drops a trigger while a run is in flight")
    func ignorePolicy() async throws {
        let probe = RunProbe()
        let host = IntentRunHost<String>()
        let env = EnvironmentValues()
        let gate = TestGate()
        defer { gate.open() }

        host.start(ProbeIntent(probe: probe, label: "a", gate: gate), environment: env, policy: .ignore)
        try #require(await probe.starts.next() == "a")
        host.start(ProbeIntent(probe: probe, label: "b"), environment: env, policy: .ignore)

        // A tail behind all work accepted by this owner. If b were accepted as
        // either queued or replacement work, it would have run before this.
        let tail = TestEvents<Void>()
        host.owner.start(policy: .queue) { tail.send(()) }
        gate.open()
        try #require(await tail.next() != nil)
        #expect(probe.finished == ["a"])
        #expect(probe.started == ["a"])
    }

    @Test("cancelAndRestart cancels the run in flight and runs the new one")
    func restartPolicy() async throws {
        let probe = RunProbe()
        let host = IntentRunHost<String>()
        let env = EnvironmentValues()
        let gate = TestGate()
        defer { gate.open() }

        host.start(
            ProbeIntent(probe: probe, label: "a", gate: gate),
            environment: env, policy: .cancelAndRestart
        )
        try #require(await probe.starts.next() == "a")
        #expect(probe.started == ["a"])
        host.start(
            ProbeIntent(probe: probe, label: "b", retirement: probe.retirement("b")),
            environment: env, policy: .cancelAndRestart
        )

        try #require(await probe.retirements.next() == "b")
        try #require(await probe.cancellations.next() == "a")
        #expect(probe.finished == ["b"])
        #expect(probe.started == ["a", "b"])
        #expect(host.executor.phase == .finished)
    }

    @Test("queue runs the second after the first")
    func queuePolicy() async throws {
        let probe = RunProbe()
        let host = IntentRunHost<String>()
        let env = EnvironmentValues()
        let gate = TestGate()
        defer { gate.open() }

        host.start(
            ProbeIntent(probe: probe, label: "a", gate: gate),
            environment: env, policy: .queue
        )
        host.start(
            ProbeIntent(probe: probe, label: "b", retirement: probe.retirement("b")),
            environment: env, policy: .queue
        )
        try #require(await probe.starts.next() == "a")
        gate.open()
        try #require(await probe.retirements.next() == "b")

        #expect(probe.started == ["a", "b"])
        #expect(probe.finished == ["a", "b"])
        #expect(probe.transitions == [.started("a"), .finished("a"), .started("b"), .finished("b")])
    }

    @Test("Releasing the owner cancels the run")
    func ownerReleaseCancels() async throws {
        let probe = RunProbe()
        let gate = TestGate()
        defer { gate.open() }
        var host: IntentRunHost<String>? = IntentRunHost<String>()
        host?.start(
            ProbeIntent(probe: probe, label: "a", gate: gate),
            environment: EnvironmentValues(), policy: .ignore
        )
        try #require(await probe.starts.next() == "a")
        #expect(probe.started == ["a"])

        host = nil
        try #require(await probe.cancellations.next() == "a")
        #expect(probe.finished.isEmpty)
    }
}

// MARK: - Triggers in a hosted view

@MainActor
private final class HookLog {
    let valueEvents = TestEvents<String>()
    let phaseEvents = TestEvents<IntentPhase>()
    private(set) var values: [String] = []
    private(set) var phases: [IntentPhase] = []

    func value(_ value: String) {
        values.append(value)
        valueEvents.send(value)
    }

    func phase(_ phase: IntentPhase) {
        phases.append(phase)
        phaseEvents.send(phase)
    }
}

private struct HookHarness: View {
    let log: HookLog
    let id: Int
    let probe: RunProbe
    let gate: TestGate

    var body: some View {
        Text("host")
            .task(id: id, ProbeIntent(probe: probe, label: "row-\(id)", gate: gate))
            .onChangeIntentValue(of: ProbeIntent.self) { value, identifier in
                log.value("\(identifier)=\(value)")
            }
            .onChangeIntentPhase(of: ProbeIntent.self) { phase, _ in
                log.phase(phase)
            }
    }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct HostedTriggerTests {
    @Test("task(_:) runs on appear and the value hook receives the result with the identifier")
    func taskRunsAndReports() async throws {
        let log = HookLog()
        let probe = RunProbe()
        let gate = TestGate()
        defer { gate.open() }

        try await withHostedView(HookHarness(log: log, id: 1, probe: probe, gate: gate)) {
            try #require(await log.phaseEvents.next() == .running)
            gate.open()
            try #require(await log.valueEvents.next() == "row-1=row-1")
            try #require(await log.phaseEvents.next() == .finished)

            #expect(log.values == ["row-1=row-1"], "values were \(log.values)")
            #expect(probe.started == ["row-1"])
            #expect(log.phases.contains(.running) && log.phases.contains(.finished))
        }
    }

    @Test("Several intents of one type are told apart by identifier")
    func identifiersTellIntentsApart() async throws {
        let log = HookLog()
        let probe = RunProbe()

        try await withHostedView(
            VStack {
                Text("a").task(ProbeIntent(probe: probe, label: "first"))
                Text("b").task(ProbeIntent(probe: probe, label: "second"))
            }
            .onChangeIntentValue(of: ProbeIntent.self) { _, identifier in
                log.value(identifier)
            }
        ) {
            let first = try #require(await log.valueEvents.next())
            let second = try #require(await log.valueEvents.next())
            #expect(Set([first, second]) == ["first", "second"], "identifiers were \(log.values)")
            #expect(Set(log.values) == ["first", "second"])
        }
    }
}

// MARK: - Shapes that must compile

@MainActor
struct OverloadShapeTests {
    @Test("The overloads accept an intent value and a builder next to SwiftUI's own")
    func overloadsCompile() {
        let probe = RunProbe()
        let intent = ProbeIntent(probe: probe, label: "x")

        _ = Text("x")
            .onSubmit(of: .text, intent)
            .onSubmit { }
            .onSubmit(of: .search, policy: .queue, intent)
            .task(intent)
            .task(id: 1, intent)
            .onOpenURL { url in ProbeIntent(probe: probe, label: url.absoluteString) }
            .onOpenURL { _ in }
            .onContinueUserActivity("x") { _ in ProbeIntent(probe: probe, label: "activity") }
            .onDisappear(ProbeLongIntent(probe: probe, label: "long"))
            .onDisappear { }

        _ = IntentToggle(isOn: false, { _ in intent }) { Text("Toggle") }
        _ = IntentButton(intent, role: .destructive, mode: .hide, handle: IntentHandle<ProbeIntent>()) { Text("Run") }
        _ = IntentButton(intent) { Text("Run") }
        _ = Text("x").onChange(of: 1, initial: true, trigger: intent, handle: IntentHandle<ProbeIntent>())

        #if !os(tvOS)
        _ = Text("x").refreshable(intent)
        #endif
        #if os(iOS) || os(macOS) || os(visionOS)
        _ = Text("x").fileImporter(
            isPresented: .constant(false),
            allowedContentTypes: [],
            allowsMultipleSelection: true
        ) { _ in intent }
        #endif
    }
}

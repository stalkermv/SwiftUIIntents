import SwiftUI
import Testing
@_spi(Testing) @testable import SwiftUIIntents

@MainActor
private func makeContext() -> IntentContextContainer {
    IntentContextContainer(environment: EnvironmentValues())
}

// MARK: - Task owner

@MainActor
@Suite("Task owner teardown", .timeLimit(.minutes(1)))
struct TaskOwnerTeardownTests {
    @Test("Releasing the owner cancels the run in flight and every queued run")
    func releaseCancelsQueuedRuns() async throws {
        let probe = RunProbe()
        let gate = TestGate()
        defer { gate.open() }
        var host: IntentRunHost<String>? = IntentRunHost<String>()
        let env = EnvironmentValues()

        host?.start(
            ProbeIntent(probe: probe, label: "a", gate: gate),
            environment: env, policy: .queue
        )
        for label in ["b", "c"] {
            host?.start(
                ProbeIntent(probe: probe, label: label, retirement: probe.retirement(label)),
                environment: env, policy: .queue
            )
        }
        try #require(await probe.starts.next() == "a")
        #expect(probe.started == ["a"])

        host = nil
        try #require(await probe.cancellations.next() == "a")
        #expect(probe.cancelled == ["a"])
        // These are the queued intents themselves, not merely a notification
        // from the first run. Neither can start after its capture was released.
        let first = try #require(await probe.retirements.next())
        let second = try #require(await probe.retirements.next())
        #expect(Set([first, second]) == ["b", "c"])
        #expect(probe.started == ["a"], "queued runs must not start after teardown")
        #expect(probe.finished.isEmpty)
    }

    @Test("cancel() stops the run in flight and drops the queued ones")
    func cancelDropsQueuedRuns() async throws {
        let owner = IntentTaskOwner()
        let probe = RunProbe()
        let gate = TestGate()
        defer { gate.open() }

        owner.start(policy: .queue) {
            _ = try? await probe.run("a", gate: gate)
        }
        owner.start(policy: .queue) { [retirement = probe.retirement("b")] in
            defer { withExtendedLifetime(retirement) {} }
            _ = try? await probe.run("b", gate: nil)
        }
        try #require(await probe.starts.next() == "a")
        #expect(probe.started == ["a"])

        owner.cancel()
        try #require(await probe.retirements.next() == "b")
        #expect(!owner.isRunning)
        #expect(probe.started == ["a"])
        #expect(probe.cancelled == ["a"])
    }

    @Test("A queued run still starts after the previous one finishes")
    func queueStillRunsInOrder() async throws {
        let owner = IntentTaskOwner()
        let probe = RunProbe()
        let gate = TestGate()
        defer { gate.open() }

        owner.start(policy: .queue) {
            _ = try? await probe.run("a", gate: gate)
        }
        owner.start(policy: .queue) { [retirement = probe.retirement("b")] in
            defer { withExtendedLifetime(retirement) {} }
            _ = try? await probe.run("b", gate: nil)
        }
        try #require(await probe.starts.next() == "a")
        #expect(probe.started == ["a"])
        gate.open()

        try #require(await probe.retirements.next() == "b")
        #expect(probe.started == ["a", "b"])
        #expect(probe.finished == ["a", "b"])
        #expect(probe.transitions == [.started("a"), .finished("a"), .started("b"), .finished("b")])
        #expect(!owner.isRunning)
    }
}

// MARK: - Supersession

@MainActor
@Suite("Superseded runs", .timeLimit(.minutes(1)))
struct SupersessionTests {
    @Test("cancelAndRestart cancels a long-running run it replaces")
    func restartCancelsLongRunning() async throws {
        let probe = RunProbe()
        let host = IntentRunHost<String>()
        let env = EnvironmentValues()
        let gate = TestGate()
        defer { gate.open() }

        // Pass the old intent without retaining it in the test. Its retirement
        // is downstream of old executor unbind and registry cleanup.
        let oldID = startOldRun()
        try #require(await probe.starts.next() == "old")
        #expect(probe.started == ["old"])
        #expect(LongRunningIntentRegistry.shared.activeIdentifiers.contains(oldID))
        host.start(
            ProbeLongIntent(probe: probe, label: "new", retirement: probe.retirement("new")),
            environment: env, policy: .cancelAndRestart
        )

        try #require(await probe.finishes.next() == "new")
        #expect(probe.finished == ["new"])
        try #require(await probe.cancellations.next() == "old")
        #expect(probe.cancelled == ["old"])
        let first = try #require(await probe.retirements.next())
        let second = try #require(await probe.retirements.next())
        #expect(Set([first, second]) == ["old", "new"])
        #expect(host.executor.phase == .finished)
        #expect(!LongRunningIntentRegistry.shared.activeIdentifiers.contains(oldID))

        func startOldRun() -> String {
            let intent = ProbeLongIntent(probe: probe, label: "old", gate: gate, retirement: probe.retirement("old"))
            host.start(intent, environment: env, policy: .cancelAndRestart)
            return intent.identifier
        }
    }

    @Test("A new run on the same executor cancels a long-running run in flight, as task(id:) does")
    func newRunCancelsLongRunning() async throws {
        let probe = RunProbe()
        let executor = IntentExecutor<String>()
        let gate = TestGate()
        defer { gate.open() }

        // Each task stands in for one task(id:) body. Cancelling the old view
        // body alone does not stop a long-running intent: the replacement does.
        let old = Task { @MainActor in
            await executor.perform(ProbeLongIntent(probe: probe, label: "old", gate: gate), context: makeContext())
        }
        try #require(await probe.starts.next() == "old")
        #expect(probe.started == ["old"])
        old.cancel()

        let new = Task { @MainActor in
            await executor.perform(ProbeLongIntent(probe: probe, label: "new"), context: makeContext())
        }
        try #require(await probe.cancellations.next() == "old")
        await old.value
        await new.value

        #expect(probe.cancelled == ["old"])
        #expect(probe.finished == ["new"])
        #expect(executor.phase == .finished)
        #expect(executor.state.value == "new")
    }

    @Test("A long-running run still outlives the view when nothing replaces it")
    func teardownLeavesLongRunningAlone() async throws {
        let probe = RunProbe()
        let executor = IntentExecutor<String>()
        let gate = TestGate()
        defer { gate.open() }

        let task = Task { @MainActor in
            await executor.perform(ProbeLongIntent(probe: probe, label: "save", gate: gate), context: makeContext())
        }
        try #require(await probe.starts.next() == "save")
        #expect(probe.started == ["save"])
        task.cancel()
        gate.open()
        await task.value

        #expect(probe.finished == ["save"])
        #expect(probe.cancelled.isEmpty)
    }
}

// MARK: - Handle binding

@MainActor
@Suite("Handle binding across runs", .timeLimit(.minutes(1)))
struct HandleBindingTests {
    @Test("An old run that finishes late leaves the handle bound to its replacement")
    func lateFinishKeepsReplacementBound() async throws {
        let probe = RunProbe()
        let executor = IntentExecutor<String>()
        let handle = IntentHandle<ProbeIntent>()
        let oldGate = TestGate()
        let oldCleanup = TestGate()
        let newGate = TestGate()
        defer {
            oldGate.open()
            oldCleanup.open()
            newGate.open()
        }

        let old = Task { @MainActor in
            await executor.perform(
                ProbeIntent(probe: probe, label: "old", gate: oldGate, holdCancellation: oldCleanup),
                context: makeContext(), handle: handle
            )
        }
        try #require(await probe.starts.next() == "old")
        #expect(probe.started == ["old"])

        let new = Task { @MainActor in
            await executor.perform(
                ProbeIntent(probe: probe, label: "new", gate: newGate), context: makeContext(), handle: handle
            )
        }
        try #require(await probe.starts.next() == "new")
        #expect(probe.started == ["old", "new"])
        try #require(await probe.cancellations.next() == "old")

        // Release the old run only after the replacement is bound and inside perform.
        old.cancel()
        oldCleanup.open()
        await old.value

        handle.cancel()
        try #require(await probe.cancellations.next() == "new", "the handle no longer reached the run in flight")
        await new.value

        #expect(probe.finished.isEmpty)
        #expect(executor.phase == .cancelled)
    }

    @Test("Unbinding an older run does not unbind a newer one")
    func unbindIsScopedToTheRun() {
        let handle = IntentHandle<ProbeIntent>()
        var cancelled: [String] = []
        let first = UUID()
        let second = UUID()

        handle.bind(run: first) { _ in cancelled.append("first") }
        handle.bind(run: second) { _ in cancelled.append("second") }
        handle.unbind(run: first)
        handle.cancel()

        #expect(cancelled == ["second"])

        handle.unbind(run: second)
        handle.cancel()
        #expect(cancelled == ["second"])
    }
}

// MARK: - Event delivery

@MainActor
@Suite("Event delivery")
struct EventDeliveryTests {
    private func events(source: UUID, _ range: ClosedRange<Int>) -> [IntentEvent] {
        range.map {
            IntentEvent(
                source: source,
                sequence: $0,
                intentType: ObjectIdentifier(ProbeIntent.self),
                identifier: "\(source)-\($0)",
                kind: .phase(.running)
            )
        }
    }

    @Test("A quiet executor's events are not delivered again however busy a sibling is")
    func quietSiblingIsNotReplayed() {
        let delivered = DeliveredIntentEvents()
        let quiet = UUID()
        let busy = UUID()
        let quietWindow = events(source: quiet, 1...32)

        #expect(delivered.fresh(quietWindow).count == 32)

        // The busy executor publishes its last 32 events on every update, and
        // the quiet one keeps publishing the same 32.
        var replayed = 0
        var busyDelivered = 0
        for newest in 1...2_000 {
            let window = events(source: busy, max(1, newest - 31)...newest)
            let fresh = delivered.fresh(quietWindow + window)
            replayed += fresh.filter { $0.source == quiet }.count
            busyDelivered += fresh.count
        }

        #expect(replayed == 0)
        #expect(busyDelivered == 2_000)
    }

    @Test("Republished events are delivered once and new ones are delivered in order")
    func deliversEachEventOnce() {
        let delivered = DeliveredIntentEvents()
        let source = UUID()

        #expect(delivered.fresh(events(source: source, 1...3)).map(\.sequence) == [1, 2, 3])
        #expect(delivered.fresh(events(source: source, 1...3)).isEmpty)
        #expect(delivered.fresh(events(source: source, 2...5)).map(\.sequence) == [4, 5])
    }

    @Test("Executors that left the tree are forgotten, live ones are kept")
    func forgetsDepartedExecutors() {
        let delivered = DeliveredIntentEvents()
        let live = UUID()
        let liveWindow = events(source: live, 1...4)
        _ = delivered.fresh(liveWindow)

        for _ in 0..<400 {
            _ = delivered.fresh(liveWindow + events(source: UUID(), 1...1))
        }

        #expect(delivered.fresh(liveWindow).isEmpty)
    }
}

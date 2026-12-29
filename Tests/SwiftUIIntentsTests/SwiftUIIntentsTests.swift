import Combine
import SwiftUI
import Testing
@_spi(Testing) @testable import SwiftUIIntents

@MainActor
struct SwiftUIIntentsTests {
    @Test("IntentExecutor stores successful results")
    func executorStoresSuccess() async throws {
        let executor = IntentExecutor<String>()
        await executor.perform(ConstantIntent(value: "done"), context: makeContext())

        guard case .success(let value) = executor.state else {
            Issue.record("Expected success state")
            return
        }

        #expect(value == "done")
        #expect(executor.latestErrorEvent == nil)
    }

    @Test("IntentExecutor stores failures and emits unique error events")
    func executorEmitsUniqueErrorEvents() async throws {
        let executor = IntentExecutor<String>()
        let intent: any Intent<String> = FailingIntent()

        await executor.perform(intent, context: makeContext())
        guard let firstEvent = executor.latestErrorEvent else {
            Issue.record("Expected first error event")
            return
        }

        guard case .failure(let firstError) = executor.state else {
            Issue.record("Expected failure state after first run")
            return
        }

        #expect(firstError.localizedDescription == SampleError.sameMessage.localizedDescription)

        await executor.perform(intent, context: makeContext())
        guard let secondEvent = executor.latestErrorEvent else {
            Issue.record("Expected second error event")
            return
        }

        guard case .failure(let secondError) = executor.state else {
            Issue.record("Expected failure state after second run")
            return
        }

        #expect(secondError.localizedDescription == SampleError.sameMessage.localizedDescription)
        #expect(firstEvent.id != secondEvent.id)
    }

    @Test("IntentExecutor installs the intent context for the intent it performs")
    func executorInstallsIntentContext() async throws {
        // Exercises `IntentExecutor.perform(_:context:)` directly. Installing the
        // context used to live one level up in `IntentBinding.perform(_:)`, so
        // anything reaching the executor another way — every executor test in
        // this file, and any future caller — trapped inside `@IntentContext` and
        // took the whole test process down with it instead of failing one test.
        let executor = IntentExecutor<String>()
        var environment = EnvironmentValues()
        environment.locale = Locale(identifier: "uk_UA")
        let context = IntentContextContainer(environment: environment)

        await executor.perform(ContextAwareIntent(), context: context)

        guard case .success(let value) = executor.state else {
            Issue.record("Expected success state, got \(executor.state)")
            return
        }

        #expect(value == "uk_UA")
    }

    @Test("IntentPicker overloads compile")
    func intentPickerOverloadsCompile() {
        let selection = "automatic"

        _ = IntentPicker(selection, { _ in ConstantIntent(value: "done") }, label: Text("Mode")) {
            Text("Automatic").tag("automatic")
        }

        if #available(iOS 18.0, macOS 15.0, tvOS 18.0, watchOS 11.0, visionOS 2.0, *) {
            _ = IntentPicker(selection, { _ in ConstantIntent(value: "done") }) {
                Text("Automatic").tag("automatic")
            } label: {
                Text("Mode")
            } currentValueLabel: {
                Text("Automatic")
            }
        }
    }

    @Test("IntentCustomPicker overloads resolve single, optional, and multiple selection")
    func intentCustomPickerOverloadsCompile() {
        let single = "automatic"
        let optional: String? = "automatic"
        let multiple: Set<String> = ["automatic"]

        _ = IntentCustomPicker(single, { value in
            let _: String = value
            return ConstantIntent(value: value)
        }) {
            Text("Automatic").tag("automatic")
        }

        _ = IntentCustomPicker(optional, { value in
            let _: String? = value
            return ConstantIntent(value: value ?? "")
        }) {
            Text("Automatic").tag("automatic")
        }

        _ = IntentCustomPicker(multiple, { value in
            let _: Set<String> = value
            return ConstantIntent(value: "\(value.count)")
        }) {
            Text("Automatic").tag("automatic")
        }

        _ = IntentCustomPicker(optional, { _ in ConstantIntent(value: "done") }, label: Text("Mode")) {
            Text("Automatic").tag("automatic")
        }

        _ = IntentCustomPicker(optional, { _ in ConstantIntent(value: "done") }) {
            Text("Automatic").tag("automatic")
        } label: {
            Text("Mode")
        } currentValueLabel: {
            Text("Automatic")
        }
    }

    @Test("Repeated equal errors stay equal for change-based observation")
    func changeBasedErrorObservationCoalescesEqualErrors() {
        let first = IntentErrorPreferenceKey.EquatableError(SampleError.sameMessage)
        let second = IntentErrorPreferenceKey.EquatableError(SampleError.sameMessage)

        #expect(first == second)
    }

    @Test("Event-based error observation treats repeated equal errors as distinct events")
    func eventBasedErrorObservationKeepsRepeatedErrorsDistinct() {
        let first = IntentErrorEvent(error: SampleError.sameMessage)
        let second = IntentErrorEvent(error: SampleError.sameMessage)

        #expect(first != second)
        #expect(first.error.localizedDescription == second.error.localizedDescription)
    }

    @Test("Combined intent executes sequentially")
    func combinedIntentExecutesSequentially() async throws {
        let intent = ConstantIntent(value: "first").combined(with: ConstantIntent(value: "second"))
        let result = try await _TestingIntentExecutor(intent, environment: EnvironmentValues()).run()

        #expect(result.0 == "first")
        #expect(result.1 == "second")
    }

    @Test("Simultaneous combined intent executes concurrently")
    func simultaneousCombinedIntentExecutesConcurrently() async throws {
        let intent = ConstantIntent(value: "left").combined(simultaneously: ConstantIntent(value: "right"))
        let result = try await _TestingIntentExecutor(intent, environment: EnvironmentValues()).run()

        #expect(result.0 == "left")
        #expect(result.1 == "right")
    }

    @Test("onReceiveIntentError emits every repeated failure", .timeLimit(.minutes(1)))
    func receiveIntentErrorEmitsEveryRepeatedFailure() async throws {
        let recorder = ErrorRecorder()
        let model = ErrorPreferenceModel()
        let view = ErrorObservationHarness(model: model, recorder: recorder)

        try await withHostedView(view) {
            model.emit(.sameMessage)
            let firstEmission = await recorder.receivedEvents.next()
            try #require(firstEmission == SampleError.sameMessage.localizedDescription)
            #expect(recorder.receivedErrors == [SampleError.sameMessage.localizedDescription])
            try #require(await recorder.changedEvents.next() == SampleError.sameMessage.localizedDescription)

            model.emit(.sameMessage)
            let secondEmission = await recorder.receivedEvents.next()
            try #require(secondEmission == SampleError.sameMessage.localizedDescription)
            #expect(
                recorder.receivedErrors
                    == [
                        SampleError.sameMessage.localizedDescription,
                        SampleError.sameMessage.localizedDescription
                    ]
            )
            #expect(recorder.changedErrors == [SampleError.sameMessage.localizedDescription])

            // A later distinct error gives the change hook its own causal
            // endpoint, even if the two preference callbacks interleave.
            model.emit(.differentMessage)
            try #require(await recorder.changedEvents.next() == SampleError.differentMessage.localizedDescription)
            #expect(recorder.changedErrors == [
                SampleError.sameMessage.localizedDescription,
                SampleError.differentMessage.localizedDescription,
            ])
        }
    }

    @Test("onChange(of:initial:trigger:) runs on appear only with initial, and again on change",
          .timeLimit(.minutes(1)))
    func onChangeTriggerExecutesIntent() async throws {
        let model = TriggerModel()
        let recorder = TriggerRecorder()
        let view = TriggerHarness(model: model, recorder: recorder)

        try await withHostedView(view) {
            try #require(await recorder.executions.next() == 0)
            #expect(recorder.count == 1)

            model.value = 1

            try #require(await recorder.executions.next() == 1)
            #expect(recorder.count == 2)
        }
    }

    private func makeContext() -> IntentContextContainer {
        IntentContextContainer(environment: EnvironmentValues())
    }
}

@MainActor
private final class ErrorRecorder {
    private(set) var changedErrors: [String] = []
    private(set) var receivedErrors: [String] = []
    let changedEvents = TestEvents<String>()
    let receivedEvents = TestEvents<String>()

    func change(_ error: any Error) {
        let description = error.localizedDescription
        changedErrors.append(description)
        changedEvents.send(description)
    }

    func receive(_ error: any Error) {
        let description = error.localizedDescription
        receivedErrors.append(description)
        receivedEvents.send(description)
    }
}

@MainActor
private struct ErrorObservationHarness: View {
    @ObservedObject var model: ErrorPreferenceModel
    let recorder: ErrorRecorder

    var body: some View {
        Text("Run")
        .preference(key: IntentErrorPreferenceKey.self, value: model.changeError)
        .preference(key: IntentErrorEventPreferenceKey.self, value: model.errorEvent)
        .onChangeIntentError { error in
            if let error {
                recorder.change(error)
            }
        }
        .onReceiveIntentError { error in
            recorder.receive(error)
        }
    }
}

@MainActor
private final class ErrorPreferenceModel: ObservableObject {
    @Published private(set) var changeError: IntentErrorPreferenceKey.EquatableError?
    @Published private(set) var errorEvent: IntentErrorEvent?

    func emit(_ error: SampleError) {
        changeError = .init(error)
        errorEvent = .init(error: error)
    }
}

@MainActor
private final class TriggerRecorder {
    private(set) var count = 0

    // Buffer the initial run even if SwiftUI executes it during hosting.
    let executions = TestEvents<Int>()

    func increment(value: Int) {
        count += 1
        executions.send(value)
    }
}

@MainActor
private final class TriggerModel: ObservableObject {
    @Published var value = 0
}

@MainActor
private struct TriggerHarness: View {
    @ObservedObject var model: TriggerModel
    let recorder: TriggerRecorder

    var body: some View {
        Text("Trigger \(model.value)")
            .onChange(of: model.value, initial: true, trigger: CountingIntent(recorder: recorder, value: model.value))
    }
}

private struct ConstantIntent: Intent {
    let value: String

    func perform(context: Context) async throws -> String {
        value
    }
}

private struct FailingIntent: Intent {
    func perform(context: Context) async throws -> String {
        throw SampleError.sameMessage
    }
}

private struct ContextAwareIntent: Intent {
    @IntentContext private var intentContext

    func perform(context _: Context) async throws -> String {
        intentContext.locale.identifier
    }
}

private struct CountingIntent: Intent {
    let recorder: TriggerRecorder
    var value = 0
    var gate: TestGate? = nil

    func perform(context _: Context) async throws -> String {
        recorder.increment(value: value)
        try await gate?.wait()
        return String(value)
    }
}

private enum SampleError: LocalizedError, Sendable {
    case sameMessage
    case differentMessage

    var errorDescription: String? {
        switch self {
        case .sameMessage: "The operation failed."
        case .differentMessage: "Another operation failed."
        }
    }
}

@MainActor
private final class RenderCounter {
    let evaluations = TestEvents<Int>()
    var bodyEvaluations = 0

    func record(_ tick: Int) {
        bodyEvaluations += 1
        evaluations.send(tick)
    }
}

@MainActor
private final class RenderTick: ObservableObject {
    @Published var value = 0
}

@MainActor
private struct RenderProbe: View {
    @ObservedObject var tick: RenderTick
    let counter: RenderCounter

    var body: some View {
        counter.record(tick.value)
        return Text("tick \(tick.value)")
    }
}

@MainActor
struct HostedViewHarnessTests {
    @Test("Hosting re-evaluates body when observed state changes", .timeLimit(.minutes(1)))
    func harnessReRenders() async throws {
        let tick = RenderTick()
        let counter = RenderCounter()

        try await withHostedView(RenderProbe(tick: tick, counter: counter)) {
            try #require(await counter.evaluations.next() == 0)
            let initial = counter.bodyEvaluations
            #expect(initial >= 1, "the view should have rendered at least once when mounted")

            tick.value = 1
            while try #require(await counter.evaluations.next()) == 0 {}

            #expect(
                counter.bodyEvaluations > initial,
                "changing observed state must re-evaluate body; got \(counter.bodyEvaluations) vs \(initial)"
            )
        }
    }
}

@MainActor
struct TestingExecutorContextTests {
    @Test("_TestingIntentExecutor supplies @IntentContext")
    func testingExecutorSuppliesContext() async throws {
        var environment = EnvironmentValues()
        environment.locale = Locale(identifier: "uk_UA")

        let executor = _TestingIntentExecutor(ContextAwareIntent(), environment: environment)
        let result = try await executor.run()

        #expect(result == "uk_UA")
    }
}

@MainActor
struct CancellationTests {
    @Test("A cancelled intent is not reported as a failure", .timeLimit(.minutes(1)))
    func cancellationIsNotAFailure() async throws {
        let executor = IntentExecutor<String>()
        let probe = RunProbe()
        let gate = TestGate()
        defer { gate.open() }
        let intent = ProbeIntent(probe: probe, label: "in flight", gate: gate)
        let context = IntentContextContainer(environment: EnvironmentValues())

        let task = Task { @MainActor in
            await executor.perform(intent, context: context)
        }

        try #require(await probe.starts.next() == "in flight", "perform never started, so nothing was cancelled")
        task.cancel()
        try #require(await probe.cancellations.next() == "in flight")
        await task.value

        #expect(executor.latestErrorEvent == nil, "cancellation must not emit a user-facing error event")

        guard case .idle = executor.state else {
            Issue.record("a cancelled intent must leave the executor in .idle, got \(executor.state)")
            return
        }
    }
}

@MainActor
struct PreferenceReduceTests {
    @Test("An idle sibling does not erase a failing sibling's error event")
    func idleSiblingPreservesFailure() {
        let failingChild = IntentErrorEvent(error: SampleError.sameMessage)
        let idleChild: IntentErrorEvent? = nil

        var value = IntentErrorEventPreferenceKey.defaultValue
        IntentErrorEventPreferenceKey.reduce(value: &value) { failingChild }
        IntentErrorEventPreferenceKey.reduce(value: &value) { idleChild }

        #expect(value?.id == failingChild.id, "folding [failed, idle] must keep the failure")
    }

    @Test("An idle sibling does not erase a failing sibling's error state")
    func idleSiblingPreservesErrorState() {
        // Build both children the way IntentButton and IntentPicker publish them:
        // `.preference(key: IntentErrorPreferenceKey.self, value: .init(binding.error))`,
        // where `binding.error` is an `Error?`. Folding a hand-written `nil` here
        // would test a value the view tree never emits.
        let failingChildError: Error? = SampleError.sameMessage
        let idleChildError: Error? = nil
        let failing: IntentErrorPreferenceKey.Value = .init(failingChildError)
        let idle: IntentErrorPreferenceKey.Value = .init(idleChildError)

        #expect(failing != nil, "a failing child must publish a value")
        #expect(idle == nil, "an idle child must publish nil, not a wrapper around a nil error")

        var value = IntentErrorPreferenceKey.defaultValue
        IntentErrorPreferenceKey.reduce(value: &value) { failing }
        IntentErrorPreferenceKey.reduce(value: &value) { idle }

        #expect(value?.error != nil, "folding [failed, idle] must keep the failure")
    }

    @Test("A later failure still replaces an earlier one")
    func laterFailureWins() {
        let first = IntentErrorEvent(error: SampleError.sameMessage)
        let second = IntentErrorEvent(error: SampleError.sameMessage)

        var value = IntentErrorEventPreferenceKey.defaultValue
        IntentErrorEventPreferenceKey.reduce(value: &value) { first }
        IntentErrorEventPreferenceKey.reduce(value: &value) { second }

        #expect(value?.id == second.id, "a real later event must still win")
    }
}

/// Each revision is a different parent body, but the input intentionally
/// stays equal. A comparison is a witness that the trigger saw that rebuild,
/// not just that the test changed the parent's model.
private struct StableTriggerInput: Equatable {
    let revision: Int
    let comparisons: TestEvents<Int>

    static func == (lhs: Self, rhs: Self) -> Bool {
        if lhs.revision != rhs.revision {
            lhs.comparisons.send(max(lhs.revision, rhs.revision))
        }
        return true
    }
}

@MainActor
private struct TriggerLifetimeParent: View {
    @ObservedObject var tick: RenderTick
    let recorder: TriggerRecorder
    let comparisons: TestEvents<Int>
    let completed: TestEvents<String>
    let gate: TestGate

    var body: some View {
        // The child is rebuilt on every evaluation of the parent body.
        Text("tick \(tick.value)")
            .onChange(
                of: StableTriggerInput(revision: tick.value, comparisons: comparisons),
                initial: true, trigger: CountingIntent(recorder: recorder, value: tick.value, gate: gate)
            )
            .onChangeIntentValue(of: CountingIntent.self) { value, _ in
                completed.send(value)
            }
    }
}

@MainActor
struct TriggerLifetimeTests {
    @Test("A trigger keeps its state when the parent rebuilds it", .timeLimit(.minutes(1)))
    func triggerStateSurvivesParentRebuild() async throws {
        let tick = RenderTick()
        let recorder = TriggerRecorder()
        let comparisons = TestEvents<Int>()
        let completed = TestEvents<String>()
        let gate = TestGate()
        defer { gate.open() }

        try await withHostedView(
            TriggerLifetimeParent(tick: tick, recorder: recorder, comparisons: comparisons, completed: completed, gate: gate)
        ) {
            try #require(await recorder.executions.next() == 0, "the trigger never ran on appear with initial: true")
            #expect(recorder.count == 1)

            var observed = 0
            for revision in 1...3 {
                tick.value = revision
                while observed < revision {
                    observed = try #require(await comparisons.next())
                }
                #expect(observed == revision)
            }

            // A replacement run on this trigger would cancel the held run.
            // The actual value hook after three comparisons proves the original
            // run and its SwiftUI reporting path survived those rebuilds.
            gate.open()
            try #require(await completed.next() == "0")
            #expect(recorder.count == 1, "the intent ran \(recorder.count) times across rebuilds")
        }
    }
}

@MainActor
private final class ButtonErrorRecorder {
    let changes = TestEvents<String>()
    let receipts = TestEvents<String>()
    private(set) var changedErrors: [String] = []
    private(set) var receivedErrors: [String] = []

    func change(_ error: any Error) {
        changedErrors.append(error.localizedDescription)
        changes.send(error.localizedDescription)
    }

    func receive(_ error: any Error) {
        receivedErrors.append(error.localizedDescription)
        receipts.send(error.localizedDescription)
    }
}

/// A failing trigger next to an idle IntentButton. The idle button must not
/// erase its sibling's failure as SwiftUI folds the two children.
@MainActor
private struct TwoTriggerHarness: View {
    let recorder: ButtonErrorRecorder

    var body: some View {
        HStack {
            Text("fail")
                .onChange(of: "stable", initial: true, trigger: FailingIntent())
            IntentButton(ConstantIntent(value: "ok")) {
                Text("idle")
            }
        }
        .onChangeIntentError { error in
            if let error {
                recorder.change(error)
            }
        }
        .onReceiveIntentError { error in
            recorder.receive(error)
        }
    }
}

@MainActor
struct IntentButtonTests {
    @Test("A failing trigger reports its error past an idle IntentButton sibling", .timeLimit(.minutes(1)))
    func failingTriggerReportsErrorPastIdleSibling() async throws {
        let recorder = ButtonErrorRecorder()

        try await withHostedView(TwoTriggerHarness(recorder: recorder)) {
            try #require(await recorder.changes.next() != nil, "the error never reached onChangeIntentError")
            try #require(await recorder.receipts.next() != nil, "the error never reached onReceiveIntentError")
            #expect(
                recorder.changedErrors == [SampleError.sameMessage.localizedDescription],
                "onChangeIntentError saw \(recorder.changedErrors)"
            )
            #expect(
                recorder.receivedErrors == [SampleError.sameMessage.localizedDescription],
                "onReceiveIntentError saw \(recorder.receivedErrors)"
            )
        }
    }
}

@MainActor
private final class RawErrorRecorder {
    let changes = TestEvents<String>()
    let successes = TestEvents<String>()
    /// Every value onChangeIntentError delivered; a delivered nil is "nil".
    private(set) var calls: [String] = []

    func change(_ error: (any Error)?) {
        let description = error?.localizedDescription ?? "nil"
        calls.append(description)
        changes.send(description)
    }
}

private struct ToggledIntent: Intent {
    let fails: Bool

    func perform(context: Context) async throws -> String {
        if fails {
            throw SampleError.sameMessage
        }
        return "ok"
    }
}

private struct ErrorTriggerParent: View {
    @ObservedObject var model: RenderTick
    let failingTick: Int
    let recorder: RawErrorRecorder

    var body: some View {
        Text("run")
            .onChange(of: model.value, initial: true, trigger: ToggledIntent(fails: model.value == failingTick))
            .onChangeIntentError { error in
                recorder.change(error)
            }
            .onChangeIntentValue(of: ToggledIntent.self) { value, _ in
                recorder.successes.send(value)
            }
    }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ChangeIntentErrorTests {
    @Test("onChangeIntentError is not called with nil when the view appears")
    func noNilOnAppear() async throws {
        let model = RenderTick()
        let recorder = RawErrorRecorder()

        try await withHostedView(ErrorTriggerParent(model: model, failingTick: 1, recorder: recorder)) {
            try #require(await recorder.successes.next() == "ok")
            #expect(recorder.calls.isEmpty, "the handler ran on appear with \(recorder.calls)")

            // The same hook must report the later real error first. Any
            // spurious initial nil would precede it in this buffered stream.
            model.value = 1
            try #require(await recorder.changes.next() == SampleError.sameMessage.localizedDescription)
            #expect(recorder.calls == [SampleError.sameMessage.localizedDescription])
        }
    }

    @Test("onChangeIntentError reports an error and then reports it cleared")
    func reportsErrorThenClear() async throws {
        let model = RenderTick()
        let recorder = RawErrorRecorder()

        try await withHostedView(ErrorTriggerParent(model: model, failingTick: 0, recorder: recorder)) {
            try #require(await recorder.changes.next() == SampleError.sameMessage.localizedDescription)
            #expect(recorder.calls == [SampleError.sameMessage.localizedDescription])

            model.value = 1
            try #require(await recorder.changes.next() == "nil")
            #expect(recorder.calls == [SampleError.sameMessage.localizedDescription, "nil"])
        }
    }
}

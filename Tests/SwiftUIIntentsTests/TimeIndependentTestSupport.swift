import SwiftUI
@testable import SwiftUIIntents

/// One buffered, test-owned queue. Only one consumer may wait at a time.
/// A cancelled test stops waiting even if the expected callback never arrives.
final class TestEvents<Value: Sendable>: Sendable {
    private let events = AsyncStream<Value>.makeStream()

    func send(_ value: Value) {
        events.continuation.yield(value)
    }

    func next() async -> Value? {
        var iterator = events.stream.makeAsyncIterator()
        return await iterator.next()
    }

    func finish() {
        events.continuation.finish()
    }

    deinit {
        events.continuation.finish()
    }
}

/// A one-run gate, opened by the test rather than a clock. Finishing the
/// stream also opens it for a waiter that hasn't reached it yet.
struct TestGate: Sendable {
    private let gate = AsyncStream<Void>.makeStream()

    func open() {
        gate.continuation.finish()
    }

    func wait() async throws {
        var iterator = gate.stream.makeAsyncIterator()
        _ = await iterator.next()
        try Task.checkCancellation()
    }
}

/// Captured only by queued work. Its retirement proves that work no longer
/// owns the closure/intent it would have needed to enter the probe later.
final class RunRetirement: Sendable {
    private let label: String
    private let retired: TestEvents<String>

    init(_ label: String, retired: TestEvents<String>) {
        self.label = label
        self.retired = retired
    }

    deinit {
        retired.send(label)
    }
}

@MainActor
final class RunProbe {
    enum Transition: Equatable {
        case started(String)
        case finished(String)
        case cancelled(String)
    }

    private(set) var transitions: [Transition] = []
    let starts = TestEvents<String>()
    let finishes = TestEvents<String>()
    let cancellations = TestEvents<String>()
    let retirements = TestEvents<String>()
    private(set) var started: [String] = []
    private(set) var finished: [String] = []
    private(set) var cancelled: [String] = []

    func retirement(_ label: String) -> RunRetirement {
        RunRetirement(label, retired: retirements)
    }

    func run(_ label: String, gate: TestGate?, holdCancellation: TestGate? = nil) async throws -> String {
        transitions.append(.started(label))
        started.append(label)
        starts.send(label)
        do {
            try await gate?.wait()
            try Task.checkCancellation()
        } catch {
            transitions.append(.cancelled(label))
            cancelled.append(label)
            cancellations.send(label)
            if let holdCancellation {
                // Keep the old perform call alive across a replacement bind,
                // despite cancellation of the old task.
                let cleanup = Task { try? await holdCancellation.wait() }
                await cleanup.value
            }
            throw error
        }
        transitions.append(.finished(label))
        finished.append(label)
        finishes.send(label)
        return label
    }
}

struct ProbeIntent: Intent {
    let probe: RunProbe
    let label: String
    var gate: TestGate? = nil
    var holdCancellation: TestGate? = nil
    var retirement: RunRetirement? = nil

    func perform(context: Context) async throws -> String {
        defer { withExtendedLifetime(retirement) {} }
        return try await probe.run(label, gate: gate, holdCancellation: holdCancellation)
    }

    var identifier: String { label }
}

struct ProbeLongIntent: LongRunningIntent {
    let probe: RunProbe
    let label: String
    var gate: TestGate? = nil
    var retirement: RunRetirement? = nil
    let identifier = UUID().uuidString

    func perform(context: Context) async throws -> String {
        defer { withExtendedLifetime(retirement) {} }
        return try await probe.run(label, gate: gate)
    }
}

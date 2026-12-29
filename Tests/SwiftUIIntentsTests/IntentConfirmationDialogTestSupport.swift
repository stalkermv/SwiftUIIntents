import Combine
import SwiftUI
import Testing
import ViewInspector
import XCTest
@testable import SwiftUIIntents

#if os(macOS) || os(iOS)
// The simulated presentation provides an observable boundary for dismissal.
// Its button is exercised through its real SwiftUI action, not an executor call.
@MainActor
struct PresentedActions<Actions: View>: View {
    @ObservedObject var dialog: DialogPresentation
    let actions: Actions

    var body: some View {
        VStack {
            Text("Presenting view")
            if dialog.isPresented {
                actions
                    .onAppear {
                        dialog.appeared?.fulfill()
                    }
                    .onDisappear {
                        dialog.disappeared?.fulfill()
                    }
                    .onReceive(dialog.press) { _ in
                        do {
                            try actions.inspect().find(button: "Confirm").tap()
                        } catch {
                            Issue.record("Couldn't activate the confirmation button: \(error)")
                        }
                    }
            }
        }
    }
}

@MainActor
final class DialogPresentation: ObservableObject {
    @Published var isPresented = false
    let press = PassthroughSubject<Void, Never>()
    var appeared: XCTestExpectation?
    var disappeared: XCTestExpectation?

    var binding: Binding<Bool> {
        Binding(get: { self.isPresented }, set: { self.isPresented = $0 })
    }
}

@MainActor
final class DialogItem {
    var value: String?
    var capturedIntent: DialogIntent?

    init(value: String?) {
        self.value = value
    }

    var binding: Binding<String?> {
        Binding(get: { self.value }, set: { self.value = $0 })
    }
}

enum DialogFailure: Error {
    case rejected
}

@MainActor
final class DialogProbe {
    let hold: Bool
    var values: [String] = []
    var thrown: [DialogFailure] = []
    var reported: [DialogFailure] = []
    var errorReceived: XCTestExpectation?
    private var started: XCTestExpectation?
    private var gate: CheckedContinuation<Void, Never>?

    init(hold: Bool = true) {
        self.hold = hold
    }

    func expectStart() -> XCTestExpectation {
        let expectation = XCTestExpectation(description: "Intent started")
        started = expectation
        return expectation
    }

    func run(value: String, fails: Bool) async throws -> String {
        values.append(value)
        if hold {
            await withCheckedContinuation { continuation in
                gate = continuation
                started?.fulfill()
                started = nil
            }
        } else {
            started?.fulfill()
            started = nil
        }
        if fails {
            thrown.append(.rejected)
            throw DialogFailure.rejected
        }
        return value
    }

    func release() {
        let pending = gate
        gate = nil
        pending?.resume()
    }
}

struct DialogIntent: Intent {
    let probe: DialogProbe
    let value: String
    var fails = false

    func perform(context: Context) async throws -> String {
        try await probe.run(value: value, fails: fails)
    }
}

@MainActor
func fixture(_ dialog: DialogPresentation, intent: DialogIntent) -> some View {
    IntentConfirmationHost(handle: nil) { (action: IntentConfirmationAction<DialogIntent>) in
        PresentedActions(dialog: dialog, actions: action.button(intent, role: .destructive) {
            Text("Confirm")
        })
    }
}

@MainActor
func basicDialog(isPresented: Binding<Bool>, intent: DialogIntent?) -> some View {
    Text("Presenting view").confirmationDialog("Confirm?", isPresented: isPresented, trigger: intent) {
        Text("Confirm")
    }
}

@MainActor
func itemDialog(item: DialogItem, probe: DialogProbe) -> some View {
    Text("Presenting view").confirmationDialog("Confirm?", item: item.binding, trigger: { value in
        let intent = DialogIntent(probe: probe, value: value)
        item.capturedIntent = intent
        return intent
    }) { _ in
        Text("Confirm")
    }
}
#endif

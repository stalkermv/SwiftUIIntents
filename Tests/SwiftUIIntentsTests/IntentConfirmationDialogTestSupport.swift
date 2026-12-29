import Combine
import SwiftUI
import Testing
import ViewInspector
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
                        dialog.appearances.send(())
                    }
                    .onDisappear {
                        dialog.disappearances.send(())
                    }
                    .onReceive(dialog.press) { press in
                        guard press != nil else { return }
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
    // In case onAppear is delivered before onReceive subscribes, buffer the
    // press for this presentation. show() clears it before a new presentation.
    let press = CurrentValueSubject<Void?, Never>(nil)
    let appearances = TestEvents<Void>()
    let disappearances = TestEvents<Void>()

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
    let started = TestEvents<String>()
    let errors = TestEvents<DialogFailure>()
    var values: [String] = []
    var thrown: [DialogFailure] = []
    private(set) var reported: [DialogFailure] = []
    private var pending: [TestGate] = []

    init(hold: Bool = true) {
        self.hold = hold
    }

    func run(value: String, fails: Bool) async throws -> String {
        values.append(value)
        let gate = hold ? TestGate() : nil
        if let gate {
            pending.append(gate)
        }
        started.send(value)
        try await gate?.wait()
        if fails {
            thrown.append(.rejected)
            throw DialogFailure.rejected
        }
        return value
    }

    func report(_ error: DialogFailure) {
        reported.append(error)
        errors.send(error)
    }

    func release() {
        for gate in pending {
            gate.open()
        }
        pending.removeAll()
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

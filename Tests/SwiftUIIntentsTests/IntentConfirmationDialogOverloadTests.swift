import Foundation
import SwiftUI
import Testing
import SwiftUIIntents

@MainActor
struct IntentConfirmationDialogOverloadTests {
    @Test("All four native title types compile with all presentation and message overloads")
    func nativeTitleShapes() {
        let view = Text("Presenter")
        let local: LocalizedStringKey = "Confirm?"
        let resource: LocalizedStringResource = "Confirm?"
        let string: Substring = "Confirm?"[...]
        let text = Text("Confirm?")
        let isPresented = Binding.constant(true)
        let item = Binding<Int?>.constant(42)
        let intent: EmptyIntent? = EmptyIntent()
        let makeIntent: (Int) -> EmptyIntent? = { _ in EmptyIntent() }
        let label: () -> Text = { Text("Confirm") }
        let message: () -> Text = { Text("Message") }
        let itemLabel: (Int) -> Text = { Text("Confirm \($0)") }
        let itemMessage: (Int) -> Text = { Text("Message \($0)") }
        let handle = IntentHandle<EmptyIntent>()

        _ = view.confirmationDialog(local, isPresented: isPresented, trigger: intent, label: label)
        _ = view.confirmationDialog(
            local, isPresented: isPresented, titleVisibility: .visible, trigger: intent,
            role: nil, handle: handle, label: label, message: message
        )
        _ = view.confirmationDialog(
            local, isPresented: isPresented, presenting: 42, trigger: makeIntent, label: itemLabel
        )
        _ = view.confirmationDialog(
            local, isPresented: isPresented, presenting: 42, trigger: makeIntent,
            label: itemLabel, message: itemMessage
        )
        _ = view.confirmationDialog(local, item: item, trigger: makeIntent, label: itemLabel)
        _ = view.confirmationDialog(local, item: item, trigger: makeIntent, label: itemLabel, message: itemMessage)

        _ = view.confirmationDialog(resource, isPresented: isPresented, trigger: intent, label: label)
        _ = view.confirmationDialog(
            resource, isPresented: isPresented, titleVisibility: .visible, trigger: intent,
            role: nil, handle: handle, label: label, message: message
        )
        _ = view.confirmationDialog(
            resource, isPresented: isPresented, presenting: 42, trigger: makeIntent, label: itemLabel
        )
        _ = view.confirmationDialog(
            resource, isPresented: isPresented, presenting: 42, trigger: makeIntent,
            label: itemLabel, message: itemMessage
        )
        _ = view.confirmationDialog(resource, item: item, trigger: makeIntent, label: itemLabel)
        _ = view.confirmationDialog(resource, item: item, trigger: makeIntent, label: itemLabel, message: itemMessage)

        _ = view.confirmationDialog(string, isPresented: isPresented, trigger: intent, label: label)
        _ = view.confirmationDialog(
            string, isPresented: isPresented, titleVisibility: .visible, trigger: intent,
            role: nil, handle: handle, label: label, message: message
        )
        _ = view.confirmationDialog(
            string, isPresented: isPresented, presenting: 42, trigger: makeIntent, label: itemLabel
        )
        _ = view.confirmationDialog(
            string, isPresented: isPresented, presenting: 42, trigger: makeIntent,
            label: itemLabel, message: itemMessage
        )
        _ = view.confirmationDialog(string, item: item, trigger: makeIntent, label: itemLabel)
        _ = view.confirmationDialog(string, item: item, trigger: makeIntent, label: itemLabel, message: itemMessage)

        _ = view.confirmationDialog(text, isPresented: isPresented, trigger: intent, label: label)
        _ = view.confirmationDialog(
            text, isPresented: isPresented, titleVisibility: .visible, trigger: intent,
            role: nil, handle: handle, label: label, message: message
        )
        _ = view.confirmationDialog(
            text, isPresented: isPresented, presenting: 42, trigger: makeIntent, label: itemLabel
        )
        _ = view.confirmationDialog(
            text, isPresented: isPresented, presenting: 42, trigger: makeIntent,
            label: itemLabel, message: itemMessage
        )
        _ = view.confirmationDialog(text, item: item, trigger: makeIntent, label: itemLabel)
        _ = view.confirmationDialog(text, item: item, trigger: makeIntent, label: itemLabel, message: itemMessage)

        _ = view.confirmationDialog("Confirm?", isPresented: isPresented, trigger: intent) {
            Text("Confirm")
        } message: {
            Text("Message")
        }
        _ = view.confirmationDialog("Native", isPresented: isPresented) {
            Button("Confirm") {}
        }
    }
}

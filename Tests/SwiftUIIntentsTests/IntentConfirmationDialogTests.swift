import Combine
import SwiftUI
import Testing
import ViewInspector
import XCTest
@testable import SwiftUIIntents

#if os(macOS) || os(iOS)
@MainActor
@Suite("Intent confirmation host and native dialog structure")
struct IntentConfirmationDialogTests {
    @Test("Pressing the host action runs the intent once")
    func hostRunsOnce() async throws {
        let dialog = DialogPresentation()
        let probe = DialogProbe()
        let intent = DialogIntent(probe: probe, value: "confirmed")
        let view = fixture(dialog, intent: intent)
        ViewHosting.host(view: view)
        defer {
            probe.release()
            ViewHosting.expel()
        }

        try await show(dialog)
        let started = probe.expectStart()
        dialog.press.send()
        try #require(await received(started))
        try await dismiss(dialog)
        probe.release()
        #expect(probe.values == ["confirmed"])
    }

    @Test("The host reports errors after its simulated actions disappear, and can run again")
    func hostReportsAfterActionsDisappearAndRunsAgain() async throws {
        let dialog = DialogPresentation()
        let probe = DialogProbe()
        let intent = DialogIntent(probe: probe, value: "confirm", fails: true)
        let view = fixture(dialog, intent: intent)
            .onReceiveIntentError(of: DialogFailure.self) { error in
                probe.reported.append(error)
                probe.errorReceived?.fulfill()
            }

        ViewHosting.host(view: view)
        defer {
            probe.release()
            ViewHosting.expel()
        }

        for attempt in 1...2 {
            try await show(dialog)
            let started = probe.expectStart()
            let failed = XCTestExpectation(description: "Error reached the presenting view")
            probe.errorReceived = failed
            dialog.press.send()
            try #require(await received(started))
            try await dismiss(dialog)
            #expect(!dialog.isPresented)
            probe.release()
            #expect(await received(failed), "Attempt \(attempt) did not report the error")
        }

        #expect(probe.values == ["confirm", "confirm"])
        #expect(probe.thrown == [.rejected, .rejected])
        #expect(probe.reported == [.rejected, .rejected])
    }

    @Test("The host reports errors while its simulated actions remain mounted")
    func hostReportsWhileActionsAreMounted() async throws {
        let dialog = DialogPresentation()
        let probe = DialogProbe()
        let view = fixture(dialog, intent: DialogIntent(probe: probe, value: "control", fails: true))
            .onReceiveIntentError(of: DialogFailure.self) { error in
                probe.reported.append(error)
                probe.errorReceived?.fulfill()
            }

        ViewHosting.host(view: view)
        defer {
            probe.release()
            ViewHosting.expel()
        }

        try await show(dialog)
        let started = probe.expectStart()
        let failed = XCTestExpectation(description: "Mounted action's error reached the hook")
        probe.errorReceived = failed
        dialog.press.send()
        try #require(await received(started))
        probe.release()

        #expect(await received(failed))
        #expect(dialog.isPresented)
        #expect(probe.reported == [.rejected])
    }

    @Test("The public Boolean dialog dismissal binding clears without running an intent")
    func booleanDismissalClearsBinding() throws {
        let dialog = DialogPresentation()
        dialog.isPresented = true
        let probe = DialogProbe()
        let view = basicDialog(isPresented: dialog.binding, intent: DialogIntent(probe: probe, value: "never"))

        try view.inspect().find(ViewType.ConfirmationDialog.self).dismiss()

        #expect(!dialog.isPresented)
        #expect(probe.values.isEmpty)
    }

    @Test("The public dialog's inspected confirmation button is disabled when its intent is nil")
    func nilDisablesConfirmation() throws {
        let view = basicDialog(isPresented: .constant(true), intent: nil)
        let button = try view.inspect().find(ViewType.ConfirmationDialog.self).actions().find(button: "Confirm")

        #expect(button.isDisabled())
        #expect(throws: InspectionError.self) {
            try button.tap()
        }
    }

    @Test("The host runs the intent captured from the item action builder after the source changes",
          arguments: [Optional<String>.none, "later choice"])
    func hostRunsCapturedItemIntent(replacement: String?) async throws {
        let item = DialogItem(value: "original choice")
        let probe = DialogProbe(hold: false)
        let view = itemDialog(item: item, probe: probe)
        let button = try view.inspect().find(ViewType.ConfirmationDialog.self).actions().find(button: "Confirm")
        #expect(!button.isDisabled())

        // Inspection evaluates the native item action builder and captures its
        // intent. This is a test of that captured intent in a separately mounted
        // host, not a tap on the public modifier's actual native presentation.
        item.value = replacement
        let presentedIntent = try #require(item.capturedIntent)
        let dialog = DialogPresentation()
        let function = UUID().uuidString
        ViewHosting.host(view: fixture(dialog, intent: presentedIntent), function: function)
        defer { ViewHosting.expel(function: function) }

        try await show(dialog)
        let started = probe.expectStart()
        dialog.press.send()

        try #require(await received(started))
        #expect(probe.values == ["original choice"])
    }

    @Test("The public item's native dismissal binding clears the source without running an intent",
          arguments: [false, true])
    func itemDismissalClearsBinding(withMessage: Bool) throws {
        let item = DialogItem(value: "original choice")
        let probe = DialogProbe()
        if withMessage {
            let view = Text("Presenting view").confirmationDialog(
                "Confirm?", item: item.binding,
                trigger: { DialogIntent(probe: probe, value: $0) }
            ) { value in
                Text("Confirm \(value)")
            } message: { value in
                Text("Message \(value)")
            }
            try view.inspect().find(ViewType.ConfirmationDialog.self).dismiss()
        } else {
            let view = itemDialog(item: item, probe: probe)
            try view.inspect().find(ViewType.ConfirmationDialog.self).dismiss()
        }

        #expect(item.value == nil)
        #expect(probe.values.isEmpty)
    }

    @Test("The public presenting builder uses its data for the label, intent and message")
    func presentingBuilderProvidesData() throws {
        let probe = DialogProbe()
        let item = DialogItem(value: "original choice")
        let view = Text("Presenting view").confirmationDialog(
            "Confirm?", isPresented: .constant(true), presenting: item.value,
            trigger: { value in
                let intent = DialogIntent(probe: probe, value: value)
                item.capturedIntent = intent
                return intent
            }
        ) { value in
            Text("Confirm \(value)")
        } message: { value in
            Text("Message \(value)")
        }

        let native = try view.inspect().find(ViewType.ConfirmationDialog.self)
        #expect(try native.actions().find(button: "Confirm original choice").isDisabled() == false)
        #expect(try native.message().find(text: "Message original choice").string() == "Message original choice")
        #expect(item.capturedIntent?.value == "original choice")
    }

    private func show(_ dialog: DialogPresentation) async throws {
        let appeared = XCTestExpectation(description: "Confirmation actions appeared")
        dialog.appeared = appeared
        dialog.isPresented = true
        try #require(await received(appeared))
    }

    private func dismiss(_ dialog: DialogPresentation) async throws {
        let disappeared = XCTestExpectation(description: "Confirmation actions disappeared")
        dialog.disappeared = disappeared
        dialog.isPresented = false
        try #require(await received(disappeared))
    }

    private func received(_ expectation: XCTestExpectation) async -> Bool {
        await XCTWaiter.fulfillment(of: [expectation], timeout: 5) == .completed
    }
}

#endif

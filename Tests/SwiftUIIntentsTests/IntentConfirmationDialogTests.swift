import Combine
import SwiftUI
import Testing
import ViewInspector
import XCTest
@testable import SwiftUIIntents

#if os(macOS) || os(iOS)
@MainActor
@Suite("Intent confirmation dialog")
struct IntentConfirmationDialogTests {
    @Test("Pressing the confirmation button runs the intent once")
    func confirmsOnce() async throws {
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

    @Test("An intent error thrown after dismissal reaches the presenting view, and another confirmation runs")
    func reportsAfterDismissalAndRunsAgain() async throws {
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

    @Test("An error is reportable while the confirmation actions remain mounted")
    func reportsWhileActionsAreMounted() async throws {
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

    @Test("Dismissing the native dialog cancels the presentation without running an intent")
    func cancellingDoesNotRun() throws {
        let dialog = DialogPresentation()
        dialog.isPresented = true
        let probe = DialogProbe()
        let view = basicDialog(isPresented: dialog.binding, intent: DialogIntent(probe: probe, value: "never"))

        try view.inspect().find(ViewType.ConfirmationDialog.self).dismiss()

        #expect(!dialog.isPresented)
        #expect(probe.values.isEmpty)
    }

    @Test("The native confirmation button is disabled when its intent is nil")
    func nilDisablesConfirmation() throws {
        let view = basicDialog(isPresented: .constant(true), intent: nil)
        let button = try view.inspect().find(ViewType.ConfirmationDialog.self).actions().find(button: "Confirm")

        #expect(button.isDisabled())
        #expect(throws: InspectionError.self) {
            try button.tap()
        }
    }

    @Test("An item confirmation uses the presented value even when its binding is cleared or replaced",
          arguments: [Optional<String>.none, "later choice"])
    func confirmsPresentedValue(replacement: String?) async throws {
        let item = DialogItem(value: "original choice")
        let probe = DialogProbe(hold: false)
        let view = itemDialog(item: item, probe: probe)
        let button = try view.inspect().find(ViewType.ConfirmationDialog.self).actions().find(button: "Confirm")
        #expect(!button.isDisabled())

        // Inspection evaluates the real native action builder. To drive the
        // resulting intent, mount the same host used by the public modifier:
        // inspecting an unmounted view doesn't install its @State owner.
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

//
//  IntentConfirmationDialog.swift
//  SwiftUIIntents
//

import SwiftUI

extension View {
    /// Presents a confirmation dialog whose button runs an intent.
    ///
    /// A `nil` intent disables the confirmation button. The system supplies the
    /// dismiss action. The run survives closing the dialog and reports to hooks
    /// on the presenting view.
    public func confirmationDialog<I: Intent, Label: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        trigger intent: I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping () -> Label
    ) -> some View {
        confirmationDialog(
            title, isPresented: isPresented, titleVisibility: titleVisibility,
            presenting: (), trigger: { _ in intent }, role: role, handle: handle
        ) { _ in
            label()
        }
    }

    /// Presents a confirmation dialog with a message and an intent button.
    ///
    /// The view this modifier is attached to owns the run. Removing that view
    /// cancels it unless the intent is a ``LongRunningIntent``. Pass `handle` to
    /// cancel an individual run explicitly.
    public func confirmationDialog<I: Intent, Label: View, Message: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        trigger intent: I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping () -> Label,
        @ViewBuilder message: @escaping () -> Message
    ) -> some View {
        confirmationDialog(
            title, isPresented: isPresented, titleVisibility: titleVisibility,
            presenting: (), trigger: { _ in intent }, role: role, handle: handle
        ) { _ in
            label()
        } message: { _ in
            message()
        }
    }

    /// Presents a confirmation dialog only when shown and `data` is non-nil.
    ///
    /// The same presented value supplies both the button label and its intent.
    public func confirmationDialog<Value, I: Intent, Label: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: Value?,
        trigger: @escaping (Value) -> I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping (Value) -> Label
    ) -> some View {
        IntentConfirmationHost(handle: handle) { action in
            confirmationDialog(
                title, isPresented: isPresented,
                titleVisibility: titleVisibility, presenting: data
            ) { value in
                action.button(trigger(value), role: role) {
                    label(value)
                }
            }
        }
    }

    /// Presents a confirmation dialog with a message, using `data` to build the
    /// button, intent and message.
    ///
    /// As in SwiftUI, the data should not change while the dialog is presented.
    /// An action uses the value supplied when SwiftUI builds it, rather than
    /// reading a later value from its source.
    public func confirmationDialog<Value, I: Intent, Label: View, Message: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: Value?,
        trigger: @escaping (Value) -> I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping (Value) -> Label,
        @ViewBuilder message: @escaping (Value) -> Message
    ) -> some View {
        IntentConfirmationHost(handle: handle) { action in
            confirmationDialog(
                title, isPresented: isPresented,
                titleVisibility: titleVisibility, presenting: data
            ) { value in
                action.button(trigger(value), role: role) {
                    label(value)
                }
            } message: { value in
                message(value)
            }
        }
    }

    /// Presents a confirmation dialog for a non-nil `item`.
    ///
    /// SwiftUI clears the binding on dismissal. A confirmation still runs the
    /// intent built from the item supplied to its action builder.
    public func confirmationDialog<Value, I: Intent, Label: View>(
        _ title: Text,
        item: Binding<Value?>,
        titleVisibility: Visibility = .automatic,
        trigger: @escaping (Value) -> I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping (Value) -> Label
    ) -> some View {
        confirmationDialog(
            title, isPresented: item.isPresentingIntentConfirmation,
            titleVisibility: titleVisibility, presenting: item.wrappedValue,
            trigger: trigger, role: role, handle: handle, label: label
        )
    }

    /// Presents a confirmation dialog with a message for a non-nil `item`.
    ///
    /// The intent, label and message use the item SwiftUI supplies to their
    /// builders, rather than reading the binding at the moment of confirmation.
    public func confirmationDialog<Value, I: Intent, Label: View, Message: View>(
        _ title: Text,
        item: Binding<Value?>,
        titleVisibility: Visibility = .automatic,
        trigger: @escaping (Value) -> I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping (Value) -> Label,
        @ViewBuilder message: @escaping (Value) -> Message
    ) -> some View {
        // Use the presenting overload on older SDKs as well. Projecting the
        // binding keeps SwiftUI's dismissal write and its transaction together.
        confirmationDialog(
            title, isPresented: item.isPresentingIntentConfirmation,
            titleVisibility: titleVisibility, presenting: item.wrappedValue,
            trigger: trigger, role: role, handle: handle, label: label, message: message
        )
    }
}

private extension Optional {
    var isPresentingIntentConfirmation: Bool {
        get { self != nil }
        set {
            if !newValue {
                self = nil
            }
        }
    }
}

/// The host is in the presenting view's hierarchy, never in the dialog's
/// actions. SwiftUI can discard those actions before the run completes.
struct IntentConfirmationHost<I: Intent, Content: View>: View {
    let handle: IntentHandle<I>?
    let content: (IntentConfirmationAction<I>) -> Content

    @State private var host = IntentRunHost<I.PerformResult>()
    @Environment(\.self) private var environment

    var body: some View {
        let runHost = host
        let environment = self.environment
        let handle = self.handle
        let action = IntentConfirmationAction<I>(isRunning: runHost.executor.phase == .running) { [weak runHost] intent in
            // The native presentation must not keep the task owner alive after
            // its presenting view is removed.
            runHost?.start(intent, environment: environment, policy: .ignore, handle: handle)
        }

        content(action)
            .intentReporting(runHost.executor)
    }
}

@MainActor
struct IntentConfirmationAction<I: Intent> {
    let isRunning: Bool
    let run: (I) -> Void

    func button<Label: View>(
        _ intent: I?,
        role: ButtonRole?,
        @ViewBuilder label: () -> Label
    ) -> some View {
        Button(role: role) {
            if let intent {
                run(intent)
            }
        } label: {
            label()
        }
        .disabled(intent == nil || isRunning)
    }
}

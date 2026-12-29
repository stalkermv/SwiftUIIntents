//
//  IntentConfirmationDialog+StringTitles.swift
//  SwiftUIIntents
//

import SwiftUI

extension View {
    /// Presents a confirmation dialog whose button runs an intent.
    @_disfavoredOverload
    public func confirmationDialog<S: StringProtocol, I: Intent, Label: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        trigger intent: I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping () -> Label
    ) -> some View {
        confirmationDialog(
            Text(title), isPresented: isPresented, titleVisibility: titleVisibility,
            trigger: intent, role: role, handle: handle, label: label
        )
    }

    /// Presents a confirmation dialog with a message whose button runs an intent.
    @_disfavoredOverload
    public func confirmationDialog<S: StringProtocol, I: Intent, Label: View, Message: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        trigger intent: I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping () -> Label,
        @ViewBuilder message: @escaping () -> Message
    ) -> some View {
        confirmationDialog(
            Text(title), isPresented: isPresented, titleVisibility: titleVisibility,
            trigger: intent, role: role, handle: handle, label: label, message: message
        )
    }

    /// Presents a confirmation dialog and builds its intent from the presented value.
    @_disfavoredOverload
    public func confirmationDialog<S: StringProtocol, Value, I: Intent, Label: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: Value?,
        trigger: @escaping (Value) -> I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping (Value) -> Label
    ) -> some View {
        confirmationDialog(
            Text(title), isPresented: isPresented, titleVisibility: titleVisibility,
            presenting: data, trigger: trigger, role: role, handle: handle, label: label
        )
    }

    /// Presents a confirmation dialog with a message and builds its intent from the presented value.
    @_disfavoredOverload
    public func confirmationDialog<S: StringProtocol, Value, I: Intent, Label: View, Message: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: Value?,
        trigger: @escaping (Value) -> I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping (Value) -> Label,
        @ViewBuilder message: @escaping (Value) -> Message
    ) -> some View {
        confirmationDialog(
            Text(title), isPresented: isPresented, titleVisibility: titleVisibility,
            presenting: data, trigger: trigger, role: role, handle: handle, label: label, message: message
        )
    }

    /// Presents a confirmation dialog and builds its intent from the presented value.
    @_disfavoredOverload
    public func confirmationDialog<S: StringProtocol, Value, I: Intent, Label: View>(
        _ title: S,
        item: Binding<Value?>,
        titleVisibility: Visibility = .automatic,
        trigger: @escaping (Value) -> I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping (Value) -> Label
    ) -> some View {
        confirmationDialog(
            Text(title), item: item, titleVisibility: titleVisibility,
            trigger: trigger, role: role, handle: handle, label: label
        )
    }

    /// Presents a confirmation dialog with a message and builds its intent from the presented value.
    @_disfavoredOverload
    public func confirmationDialog<S: StringProtocol, Value, I: Intent, Label: View, Message: View>(
        _ title: S,
        item: Binding<Value?>,
        titleVisibility: Visibility = .automatic,
        trigger: @escaping (Value) -> I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping (Value) -> Label,
        @ViewBuilder message: @escaping (Value) -> Message
    ) -> some View {
        confirmationDialog(
            Text(title), item: item, titleVisibility: titleVisibility,
            trigger: trigger, role: role, handle: handle, label: label, message: message
        )
    }
}

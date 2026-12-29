//
//  IntentConfirmationDialog+LocalizedTitles.swift
//  SwiftUIIntents
//

import SwiftUI

extension View {
    /// Presents a confirmation dialog whose button runs an intent.
    public func confirmationDialog<I: Intent, Label: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        trigger intent: I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping () -> Label
    ) -> some View {
        confirmationDialog(
            Text(titleKey), isPresented: isPresented, titleVisibility: titleVisibility,
            trigger: intent, role: role, handle: handle, label: label
        )
    }

    /// Presents a confirmation dialog with a message whose button runs an intent.
    public func confirmationDialog<I: Intent, Label: View, Message: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        trigger intent: I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping () -> Label,
        @ViewBuilder message: @escaping () -> Message
    ) -> some View {
        confirmationDialog(
            Text(titleKey), isPresented: isPresented, titleVisibility: titleVisibility,
            trigger: intent, role: role, handle: handle, label: label, message: message
        )
    }

    /// Presents a confirmation dialog and builds its intent from the presented value.
    public func confirmationDialog<Value, I: Intent, Label: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: Value?,
        trigger: @escaping (Value) -> I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping (Value) -> Label
    ) -> some View {
        confirmationDialog(
            Text(titleKey), isPresented: isPresented, titleVisibility: titleVisibility,
            presenting: data, trigger: trigger, role: role, handle: handle, label: label
        )
    }

    /// Presents a confirmation dialog with a message and builds its intent from the presented value.
    public func confirmationDialog<Value, I: Intent, Label: View, Message: View>(
        _ titleKey: LocalizedStringKey,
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
            Text(titleKey), isPresented: isPresented, titleVisibility: titleVisibility,
            presenting: data, trigger: trigger, role: role, handle: handle, label: label, message: message
        )
    }

    /// Presents a confirmation dialog and builds its intent from the presented value.
    public func confirmationDialog<Value, I: Intent, Label: View>(
        _ titleKey: LocalizedStringKey,
        item: Binding<Value?>,
        titleVisibility: Visibility = .automatic,
        trigger: @escaping (Value) -> I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping (Value) -> Label
    ) -> some View {
        confirmationDialog(
            Text(titleKey), item: item, titleVisibility: titleVisibility,
            trigger: trigger, role: role, handle: handle, label: label
        )
    }

    /// Presents a confirmation dialog with a message and builds its intent from the presented value.
    public func confirmationDialog<Value, I: Intent, Label: View, Message: View>(
        _ titleKey: LocalizedStringKey,
        item: Binding<Value?>,
        titleVisibility: Visibility = .automatic,
        trigger: @escaping (Value) -> I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping (Value) -> Label,
        @ViewBuilder message: @escaping (Value) -> Message
    ) -> some View {
        confirmationDialog(
            Text(titleKey), item: item, titleVisibility: titleVisibility,
            trigger: trigger, role: role, handle: handle, label: label, message: message
        )
    }

    /// Presents a confirmation dialog whose button runs an intent.
    @_disfavoredOverload
    public func confirmationDialog<I: Intent, Label: View>(
        _ titleResource: LocalizedStringResource,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        trigger intent: I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping () -> Label
    ) -> some View {
        confirmationDialog(
            Text(titleResource), isPresented: isPresented, titleVisibility: titleVisibility,
            trigger: intent, role: role, handle: handle, label: label
        )
    }

    /// Presents a confirmation dialog with a message whose button runs an intent.
    @_disfavoredOverload
    public func confirmationDialog<I: Intent, Label: View, Message: View>(
        _ titleResource: LocalizedStringResource,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        trigger intent: I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping () -> Label,
        @ViewBuilder message: @escaping () -> Message
    ) -> some View {
        confirmationDialog(
            Text(titleResource), isPresented: isPresented, titleVisibility: titleVisibility,
            trigger: intent, role: role, handle: handle, label: label, message: message
        )
    }

    /// Presents a confirmation dialog and builds its intent from the presented value.
    @_disfavoredOverload
    public func confirmationDialog<Value, I: Intent, Label: View>(
        _ titleResource: LocalizedStringResource,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: Value?,
        trigger: @escaping (Value) -> I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping (Value) -> Label
    ) -> some View {
        confirmationDialog(
            Text(titleResource), isPresented: isPresented, titleVisibility: titleVisibility,
            presenting: data, trigger: trigger, role: role, handle: handle, label: label
        )
    }

    /// Presents a confirmation dialog with a message and builds its intent from the presented value.
    @_disfavoredOverload
    public func confirmationDialog<Value, I: Intent, Label: View, Message: View>(
        _ titleResource: LocalizedStringResource,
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
            Text(titleResource), isPresented: isPresented, titleVisibility: titleVisibility,
            presenting: data, trigger: trigger, role: role, handle: handle, label: label, message: message
        )
    }

    /// Presents a confirmation dialog and builds its intent from the presented value.
    @_disfavoredOverload
    public func confirmationDialog<Value, I: Intent, Label: View>(
        _ titleResource: LocalizedStringResource,
        item: Binding<Value?>,
        titleVisibility: Visibility = .automatic,
        trigger: @escaping (Value) -> I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping (Value) -> Label
    ) -> some View {
        confirmationDialog(
            Text(titleResource), item: item, titleVisibility: titleVisibility,
            trigger: trigger, role: role, handle: handle, label: label
        )
    }

    /// Presents a confirmation dialog with a message and builds its intent from the presented value.
    @_disfavoredOverload
    public func confirmationDialog<Value, I: Intent, Label: View, Message: View>(
        _ titleResource: LocalizedStringResource,
        item: Binding<Value?>,
        titleVisibility: Visibility = .automatic,
        trigger: @escaping (Value) -> I?,
        role: ButtonRole? = .destructive,
        handle: IntentHandle<I>? = nil,
        @ViewBuilder label: @escaping (Value) -> Label,
        @ViewBuilder message: @escaping (Value) -> Message
    ) -> some View {
        confirmationDialog(
            Text(titleResource), item: item, titleVisibility: titleVisibility,
            trigger: trigger, role: role, handle: handle, label: label, message: message
        )
    }
}

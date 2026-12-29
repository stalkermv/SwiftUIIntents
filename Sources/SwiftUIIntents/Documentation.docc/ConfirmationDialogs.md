# Confirmation Dialogs

Run an intent when the user confirms, without tying the run to the dialog.

```swift
Button("Delete…") {
    isAsking = true
}
.confirmationDialog(
    "Delete “\(chat.title)”?",
    isPresented: $isAsking,
    titleVisibility: .visible,
    trigger: DeleteChatIntent(id: chat.id)
) {
    Text("Delete")
} message: {
    Text("The chat and its messages can't be restored.")
}
.onReceiveIntentError { error in
    errorMessage = error.localizedDescription
}
```

The first closure supplies the label of the confirmation button, not a button
of its own. Use a `Text` label for the system dialogs on iOS, tvOS and watchOS.
The default role is `.destructive`; pass `role: nil` for an ordinary
confirmation. SwiftUI supplies the dismiss action, which runs no intent.
A `nil` intent disables the confirmation button.

The presenting view owns the run, so closing the dialog does not cancel it
or remove its reporting. Apply value, phase and error hooks after the
`.confirmationDialog` modifier, as shown above, or on an ancestor that wraps
its result. Reopening the dialog while a run is in flight shows a disabled
confirmation button, and `isLoading` is set in the environment. A second
confirmation is ignored while the run is active. Removing the presenting
view cancels the run unless it is a ``LongRunningIntent``. To cancel it
directly, pass an ``IntentHandle`` as `handle:`.

Like other trigger modifiers, `.confirmationDialog` reports its own run in
place of the reports from triggers inside the view it is applied to. Put it on
a view that contains no other trigger, or beside other triggers in a separate
background view.

The intent and its environment are the values captured for the presentation.
SwiftUI may keep the existing button while a dialog is open; do not rely on
changes to the intent, environment or presented data refreshing that button.
Dismiss the dialog and present it again to use new values.

## Confirm an item

Pass an optional item binding and build the intent, label and message from the
value SwiftUI presents. Each action uses the value supplied when SwiftUI
builds it, not a later read of the binding at the moment it runs. SwiftUI
clears the binding when the dialog is dismissed.

```swift
.confirmationDialog(
    "Delete chat?",
    item: $chatToDelete,
    trigger: { chat in DeleteChatIntent(id: chat.id) }
) { chat in
    Text("Delete \(chat.title)")
}
```

Use `isPresented:presenting:` if the presentation Boolean and its optional
value are separate. All three forms accept a `LocalizedStringKey`,
`LocalizedStringResource`, `StringProtocol` or `Text` title, with or without a
message.

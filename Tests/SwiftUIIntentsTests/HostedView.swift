import SwiftUI

#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit) && !os(watchOS)
import UIKit
#endif

/// Each test owns a mounted view and its host. Initial layout attaches the
/// graph; callers await a body, lifecycle, or intent callback for subsequent
/// updates instead of trying to guess when SwiftUI becomes quiescent.
@MainActor
func withHostedView<V: View>(
    _ view: V,
    _ body: @MainActor () async throws -> Void
) async rethrows {
    #if canImport(AppKit)
    let host = NSHostingView(rootView: view)
    host.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = NSWindow(
        contentRect: host.frame,
        styleMask: [.borderless],
        backing: .buffered,
        defer: false
    )
    window.contentView = host
    window.isReleasedWhenClosed = false
    window.ignoresMouseEvents = true
    window.alphaValue = 0
    window.orderBack(nil)
    host.layoutSubtreeIfNeeded()
    defer {
        window.orderOut(nil)
        window.contentView = nil
    }
    #elseif canImport(UIKit) && !os(watchOS)
    let controller = UIHostingController(rootView: view)
    controller.view.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = UIWindow(frame: controller.view.frame)
    window.rootViewController = controller
    window.isHidden = false
    controller.view.layoutIfNeeded()
    defer {
        window.isHidden = true
        window.rootViewController = nil
    }
    #else
    #error("withHostedView mounts its view in an NSWindow or a UIWindow, and watchOS has neither. Tests using it cannot run there.")
    #endif

    try await body()
}

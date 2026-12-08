import AppKit
import SwiftUI

/// Seconds as 1:05.
func clock(_ seconds: Double) -> String {
    let whole = Int(seconds.rounded(.up))
    return String(format: "%d:%02d", whole / 60, whole % 60)
}

/// Horizon is rarely the active app, and a click on an inactive app's window normally only
/// activates it. Here the first click must already press the button.
final class FirstClickHost<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Covers every screen for the length of a break.
@MainActor
final class BreakOverlay {
    private final class Window: NSWindow {
        // A borderless window refuses the keyboard unless told otherwise; Escape must reach the skip button.
        override var canBecomeKey: Bool { true }
    }

    private var windows: [NSWindow] = []
    private var previousApp: NSRunningApplication?

    func show(_ view: some View) {
        hide()
        previousApp = NSWorkspace.shared.frontmostApplication
        windows = NSScreen.screens.map { screen in
            let window = Window(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            window.isOpaque = false
            window.backgroundColor = .clear
            window.isReleasedWhenClosed = false
            window.contentView = FirstClickHost(rootView: view)
            window.setFrame(screen.frame, display: true)
            window.alphaValue = 0
            window.orderFrontRegardless()
            return window
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.8
            windows.forEach { $0.animator().alphaValue = 1 }
        }
        // macOS may refuse the activation; then the overlay still covers the screen, only typing
        // keeps going to the app below.
        NSApp.activate()
        windows.first?.makeKey()
    }

    func hide() {
        windows.forEach { $0.orderOut(nil) }
        windows = []
        previousApp?.activate()
        previousApp = nil
    }
}

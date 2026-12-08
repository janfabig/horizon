import AppKit
import IOKit.pwr_mgt
import SwiftUI
import Testing
@testable import Horizon
@testable import HorizonCore

/// Lays every screen out in a window that is never shown. With HORIZON_SNAPSHOTS set to a folder,
/// the pictures are saved there to look at: `HORIZON_SNAPSHOTS=/tmp/shots make test`.
@MainActor
@Suite("Screens")
struct ScreenTests {
    @Test("every screen lays out")
    func screensLayOut() throws {
        _ = NSApplication.shared
        var settings = Settings()
        settings.focusApps = [FocusApp(bundleID: "com.apple.Keynote", name: "Keynote")]
        let now = Date()
        let current = Break(startedAt: now.addingTimeInterval(-8), endsAt: now.addingTimeInterval(12))

        let screens: [(String, NSBitmapImageRep)] = [
            ("break", picture(BreakView(model: AppModel(engine: Engine()), current: current), NSSize(width: 1470, height: 956))),
            ("settings", picture(SettingsForm(settings: .constant(settings)), NSSize(width: 520, height: 620))),
        ]
        for (name, image) in screens {
            #expect(image.size.width > 100 && image.size.height > 30, "\(name) has no size")
            if let folder = ProcessInfo.processInfo.environment["HORIZON_SNAPSHOTS"] {
                try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name).png"))
            }
        }
    }

    @Test("the detectors answer without a permission prompt or a crash")
    func detectorsAnswer() {
        _ = NSApplication.shared
        #expect(Detectors.idleSeconds() >= 0)
        _ = Detectors.blocker(Settings())
    }

    @Test("a wake lock named like a player counts as video, one from a keep-awake tool does not")
    func videoByWakeLockName() {
        func held(_ name: String) -> Bool {
            var id = IOPMAssertionID(0)
            IOPMAssertionCreateWithName("PreventUserIdleDisplaySleep" as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), name as CFString, &id)
            defer { IOPMAssertionRelease(id) }
            return Detectors.videoPlaying()
        }
        // Whatever plays on this Mac while the tests run must not decide the result.
        let before = Detectors.videoPlaying()
        #expect(held("Video Wake Lock"))
        #expect(held("Keep-awake tool (Display)") == before)
    }

    private func picture(_ view: some View, _ size: NSSize) -> NSBitmapImageRep {
        let host = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let image = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
        host.cacheDisplay(in: host.bounds, to: image)
        return image
    }
}

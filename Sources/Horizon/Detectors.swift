import AppKit
import CoreAudio
import CoreMediaIO
import HorizonCore
import IOKit.pwr_mgt

/// Reads what the Mac is busy with. Nothing here needs a permission: no key is read, no screen
/// captured, only "is something running" questions to the system.
@MainActor
enum Detectors {
    static func idleSeconds() -> Double {
        // ~0 is kCGAnyInputEventType: any key, click or move.
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
    }

    static func typingOrDragging() -> Bool {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) < 2
            || CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .leftMouseDragged) < 1
    }

    /// Why a break would be unwelcome right now, or nil.
    static func blocker(_ settings: Settings) -> String? {
        if settings.pauseForCalls, microphoneInUse() || cameraInUse() { return "Call" }
        if settings.pauseForScreenRecording, screenWatched() { return "Screen recording" }
        if settings.pauseForVideo, videoPlaying() { return "Video" }

        let front = NSWorkspace.shared.frontmostApplication
        let fullscreen = frontIsFullscreen()
        if settings.pauseForGames, fullscreen, let url = front?.bundleURL,
           (Bundle(url: url)?.object(forInfoDictionaryKey: "LSApplicationCategoryType") as? String)?.contains("games") == true {
            return "Game"
        }
        for app in settings.focusApps {
            let isFront = front?.bundleIdentifier == app.bundleID
            let holds = switch app.mode {
            case .frontmost: isFront
            case .frontmostFullscreen: isFront && fullscreen
            case .open: !NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleID).isEmpty
            }
            if holds { return app.name }
        }
        return nil
    }

    // shortcut: only the default input device is asked, and it cannot tell a call from dictation.
    // List the processes that record (kAudioHardwarePropertyProcessObjectList) to exclude apps.
    private static func microphoneInUse() -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == noErr else { return false }
        address.mSelector = kAudioDevicePropertyDeviceIsRunningSomewhere
        var running: UInt32 = 0
        size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(device, &address, 0, nil, &size, &running) == noErr && running != 0
    }

    private static func cameraInUse() -> Bool {
        var address = CMIOObjectPropertyAddress(
            mSelector: CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices),
            mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
            mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
        let system = CMIOObjectID(kCMIOObjectSystemObject)
        var size: UInt32 = 0
        guard CMIOObjectGetPropertyDataSize(system, &address, 0, nil, &size) == 0 else { return false }
        var devices = [CMIOObjectID](repeating: 0, count: Int(size) / MemoryLayout<CMIOObjectID>.size)
        var used: UInt32 = 0
        guard CMIOObjectGetPropertyData(system, &address, 0, nil, size, &used, &devices) == 0 else { return false }
        address.mSelector = CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere)
        return devices.contains { device in
            var running: UInt32 = 0
            return CMIOObjectGetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &used, &running) == 0 && running != 0
        }
    }

    /// A playing video keeps the display awake and says so to the power management, under a name
    /// such as "Video Wake Lock" or "WebKit Media Playback".
    // shortcut: goes by the name of the wake lock, so that keep-awake tools (Amphetamine,
    // caffeinate) do not count as video. A player that names its lock otherwise is missed: add its
    // word here.
    static func videoPlaying() -> Bool {
        var raw: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&raw) == kIOReturnSuccess,
              let byProcess = raw?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return false }
        return byProcess.values.joined().contains { assertion in
            let name = (assertion[kIOPMAssertionNameKey] as? String ?? "").lowercased()
            return ["PreventUserIdleDisplaySleep", "NoDisplaySleepAssertion"].contains(assertion[kIOPMAssertionTypeKey] as? String)
                && ["video", "playback", "playing", "media", "wake lock"].contains(where: name.contains)
        }
    }

    /// True in a full-screen Space and in games that hide the menu bar.
    private static func frontIsFullscreen() -> Bool {
        !NSApp.currentSystemPresentationOptions.isDisjoint(with: [.fullScreen, .hideMenuBar])
    }

    // shortcut: macOS has no public "the screen is being recorded" call. This private one is looked
    // up by name, so a macOS without it only loses this detector.
    private static let watcherPresent = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGSIsScreenWatcherPresent")
        .map { unsafeBitCast($0, to: (@convention(c) () -> Bool).self) }

    private static func screenWatched() -> Bool { watcherPresent?() ?? false }
}

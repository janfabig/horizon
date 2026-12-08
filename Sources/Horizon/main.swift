import AppKit
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel()
    private var menu: StatusMenu?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Start at login by default. Added once: after that the choice in Settings or in System
        // Settings stands. Only an installed copy is added, never one run from the build folder.
        let added = "addedToLoginItems"
        if Bundle.main.bundlePath.contains("/Applications/"), !UserDefaults.standard.bool(forKey: added),
           (try? SMAppService.mainApp.register()) != nil {
            UserDefaults.standard.set(true, forKey: added)
        }
        menu = StatusMenu(model: model)
        model.start()
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    // No Dock icon when started outside its bundle either.
    app.setActivationPolicy(.accessory)
    app.run()
}

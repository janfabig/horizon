import AppKit
import HorizonCore
import SwiftUI

// SwiftUI has a Settings of its own; in this app the word means the user's settings.
typealias Settings = HorizonCore.Settings

/// Runs the engine once a second and shows the break when it asks for one.
@MainActor
final class AppModel: ObservableObject {
    @Published var engine: Engine {
        didSet {
            if engine.settings != oldValue.settings {
                UserDefaults.standard.set(try? JSONEncoder().encode(engine.settings), forKey: "settings")
            }
        }
    }
    /// Called after every step, for the menu bar.
    var onChange: () -> Void = {}

    private let overlay = BreakOverlay()
    // Without this, macOS naps an app without windows and its timer fires late.
    private let awake = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Break timer")

    init(engine: Engine = Engine(settings: AppModel.storedSettings())) {
        self.engine = engine
    }

    func start() {
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        // Common mode: the timer keeps running while a menu is open.
        RunLoop.main.add(timer, forMode: .common)
    }

    private func tick() {
        let inputs = Inputs(
            idleSeconds: Detectors.idleSeconds(),
            typing: Detectors.typingOrDragging(),
            blocker: Detectors.blocker(engine.settings))
        handle(engine.tick(now: Date(), inputs: inputs))
    }

    // MARK: Actions

    func startBreak() { handle(engine.startBreak(now: Date())) }
    func skip() { handle(engine.skip(now: Date())) }

    /// Without minutes: until resumed.
    func pause(minutes: Int?) {
        engine.pause(until: minutes.map { Date().addingTimeInterval(Double($0) * 60) })
        handle([])
    }

    func resume() {
        engine.resume()
        handle([])
    }

    private func handle(_ events: [Event]) {
        for event in events {
            switch event {
            case .breakStarted(let current): overlay.show(BreakView(model: self, current: current))
            case .breakEnded: overlay.hide()
            }
        }
        onChange()
    }

    /// Saved values laid over the defaults, so a setting added in a later version starts at its default
    /// instead of making the whole saved set unreadable.
    nonisolated static func storedSettings() -> Settings {
        guard let data = UserDefaults.standard.data(forKey: "settings"),
              let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let defaults = try? JSONSerialization.jsonObject(with: JSONEncoder().encode(Settings())) as? [String: Any],
              let merged = try? JSONSerialization.data(withJSONObject: defaults.merging(saved) { _, saved in saved })
        else { return Settings() }
        return (try? JSONDecoder().decode(Settings.self, from: merged)) ?? Settings()
    }
}

import AppKit
import HorizonCore
import SwiftUI

/// A menu item that runs a closure.
private final class Item: NSMenuItem {
    private let run: () -> Void

    init(_ title: String, _ run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) { fatalError("not used") }

    @objc private func fire() { run() }
}

/// The icon in the menu bar: time to the next break, and the menu behind it.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let model: AppModel
    private var settingsWindow: NSWindow?

    init(model: AppModel) {
        self.model = model
        super.init()
        item.button?.image = NSImage(systemSymbolName: "sun.horizon.fill", accessibilityDescription: "Horizon")
        item.button?.imagePosition = .imageLeading
        item.button?.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        model.onChange = { [weak self] in self?.refresh() }
        refresh()
    }

    /// Whole minutes, and seconds only in the last minute: a clock that ticks all day distracts.
    private func refresh() {
        var title = ""
        if case .working(let seconds) = model.engine.status(now: Date()) {
            title = seconds >= 60 ? "\((seconds + 59) / 60)m" : "\(seconds)s"
        }
        item.button?.title = title
        // Dimmed while no break is coming: paused, or waiting for a call to end.
        item.button?.appearsDisabled = title.isEmpty
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let model = model
        let now = Date()
        menu.removeAllItems()
        menu.addItem(withTitle: headline(model.engine.status(now: now)), action: nil, keyEquivalent: "")
        menu.addItem(.separator())

        switch model.engine.phase {
        case .working:
            menu.addItem(Item("Start Break Now") { model.startBreak() })
            if model.engine.canSkip(now: now) { menu.addItem(Item("Skip Next Break") { model.skip() }) }
            let pause = NSMenuItem(title: "Pause", action: nil, keyEquivalent: "")
            pause.submenu = NSMenu()
            for (title, minutes) in [("For 15 Minutes", 15), ("For 30 Minutes", 30), ("For 1 Hour", 60)] {
                pause.submenu?.addItem(Item(title) { model.pause(minutes: minutes) })
            }
            pause.submenu?.addItem(Item("Until I Resume") { model.pause(minutes: nil) })
            menu.addItem(pause)
        case .paused:
            menu.addItem(Item("Resume") { model.resume() })
        case .onBreak:
            break
        }

        menu.addItem(.separator())
        menu.addItem(Item("Settings…") { [weak self] in self?.openSettings() })
        menu.addItem(Item("Quit Horizon") { NSApp.terminate(nil) })
    }

    private func headline(_ status: Status) -> String {
        switch status {
        case .working(let seconds): "Next break in \(clock(Double(seconds)))"
        case .waiting(let reason): "Breaks are waiting: \(reason)"
        case .onBreak: "On a break"
        case .paused(let until): until.map { "Paused until \($0.formatted(date: .omitted, time: .shortened))" } ?? "Paused"
        }
    }

    private func openSettings() {
        let window = settingsWindow ?? {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model)))
            window.title = "Horizon Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
            return window
        }()
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }
}

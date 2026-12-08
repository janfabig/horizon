import AppKit
import HorizonCore
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        SettingsForm(settings: $model.engine.settings)
            .frame(width: 520, height: 680)
    }
}

struct SettingsForm: View {
    @Binding var settings: Settings
    @State private var startsAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Section("Breaks") {
                TextField("Minutes between breaks", value: atLeast(1, $settings.workMinutes), format: wholeNumber)
                TextField("Seconds per break", value: atLeast(1, $settings.breakSeconds), format: wholeNumber)
                TextField("Motto on the break screen", text: $settings.motto)
                Picker("Skipping", selection: $settings.skipDifficulty) {
                    Text("Casual: at any time").tag(SkipDifficulty.casual)
                    Text("Balanced: after 5 seconds").tag(SkipDifficulty.balanced)
                    Text("Hardcore: never").tag(SkipDifficulty.hardcore)
                }
            }
            Section("Smart Pause: breaks wait during") {
                Toggle("Calls (microphone or camera in use)", isOn: $settings.pauseForCalls)
                Toggle("Video playback", isOn: $settings.pauseForVideo)
                Toggle("Full-screen games", isOn: $settings.pauseForGames)
                Toggle("Screen recording or sharing", isOn: $settings.pauseForScreenRecording)
                TextField("Seconds to wait afterwards", value: atLeast(0, $settings.cooldownSeconds), format: wholeNumber)
            }
            Section("Smart Pause: breaks wait in these apps") {
                ForEach($settings.focusApps) { $app in
                    HStack {
                        Text(app.name)
                        Spacer()
                        Picker("When", selection: $app.mode) {
                            Text("When in front").tag(FocusAppMode.frontmost)
                            Text("In front and full screen").tag(FocusAppMode.frontmostFullscreen)
                            Text("While open").tag(FocusAppMode.open)
                        }
                        .labelsHidden()
                        .fixedSize()
                        Button(role: .destructive) { settings.focusApps.removeAll { $0.id == app.id } } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Remove \(app.name)")
                    }
                }
                Button("Add App…", action: addApp)
            }
            Section {
                Toggle("Start at login", isOn: $startsAtLogin)
                    .onChange(of: startsAtLogin) { _, wanted in
                        let service = SMAppService.mainApp
                        guard wanted != (service.status == .enabled) else { return }
                        do {
                            if wanted { try service.register() } else { try service.unregister() }
                        } catch {
                            // macOS may refuse or want approval first; its Login Items page lets the user decide.
                            SMAppService.openSystemSettingsLoginItems()
                        }
                        startsAtLogin = service.status == .enabled
                    }
            }
        }
        .formStyle(.grouped)
    }

    /// 1200 as "1200", not "1.200".
    private var wholeNumber: IntegerFormatStyle<Int> { .number.grouping(.never) }

    /// Keeps a typed time from going below what makes sense. Only a lower bound: an upper one
    /// would rewrite the number while it is still being typed.
    private func atLeast(_ minimum: Int, _ value: Binding<Int>) -> Binding<Int> {
        Binding(get: { value.wrappedValue }, set: { value.wrappedValue = max(minimum, $0) })
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK, let url = panel.url, let bundleID = Bundle(url: url)?.bundleIdentifier,
              !settings.focusApps.contains(where: { $0.bundleID == bundleID }) else { return }
        settings.focusApps.append(FocusApp(bundleID: bundleID, name: FileManager.default.displayName(atPath: url.path)))
    }
}

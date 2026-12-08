import AppKit
import HorizonCore
import SwiftUI

/// The desktop, blurred, as macOS shows it behind its own full-screen panels.
private struct Backdrop: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .fullScreenUI
        view.blendingMode = .behindWindow
        // Active even when macOS did not make the break window the key window.
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

/// The break itself: what covers each screen. Colours and font are the system's, so it follows
/// light and dark mode and the user's accent colour.
struct BreakView: View {
    @ObservedObject var model: AppModel
    let current: Break

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { context in
            let left = max(0, current.endsAt.timeIntervalSince(context.date))
            ZStack {
                Backdrop()
                VStack(spacing: 32) {
                    ZStack {
                        Circle().stroke(.quaternary, lineWidth: 6)
                        Circle()
                            .trim(from: 0, to: left / current.endsAt.timeIntervalSince(current.startedAt))
                            .stroke(.tint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Text(clock(left))
                            .font(.system(size: 64, weight: .bold))
                            .monospacedDigit()
                    }
                    .frame(width: 260, height: 260)
                    VStack(spacing: 12) {
                        Text("Look at something far away.")
                            .font(.title)
                        let motto = model.engine.settings.motto.trimmingCharacters(in: .whitespaces)
                        if !motto.isEmpty {
                            Text(motto)
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(.tint)
                        }
                    }
                    // Hardcore shows no way out.
                    if model.engine.settings.skipDifficulty != .hardcore {
                        Button("Skip Break") { model.skip() }
                            .controlSize(.large)
                            .keyboardShortcut(.cancelAction)
                            .disabled(!model.engine.canSkip(now: context.date))
                    }
                }
            }
        }
        .ignoresSafeArea()
    }
}

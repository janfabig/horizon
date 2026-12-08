import Foundation

/// How hard it is to get out of a break.
public enum SkipDifficulty: String, Codable, CaseIterable, Sendable {
    /// Skip at any time.
    case casual
    /// Skip only after the break has run for a few seconds.
    case balanced
    /// No skipping.
    case hardcore
}

/// When an app on the deep-focus list holds breaks back.
public enum FocusAppMode: String, Codable, CaseIterable, Sendable {
    case frontmost, frontmostFullscreen, open
}

/// An app in which breaks should wait.
public struct FocusApp: Codable, Identifiable, Equatable, Sendable {
    public var id: String { bundleID }
    public var bundleID: String
    public var name: String
    public var mode = FocusAppMode.frontmost

    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
}

/// Everything the user can change. The defaults follow the 20-20-20 rule.
public struct Settings: Codable, Equatable, Sendable {
    public var workMinutes = 20
    public var breakSeconds = 20
    public var skipDifficulty = SkipDifficulty.balanced
    /// A line of the user's own on the break screen. Empty shows none.
    public var motto = "Don't take things for granted."

    // Smart Pause
    public var pauseForCalls = true
    public var pauseForVideo = true
    public var pauseForGames = true
    public var pauseForScreenRecording = true
    public var focusApps: [FocusApp] = []
    /// After a call or video ends, a due break waits this long.
    public var cooldownSeconds = 60

    public init() {}
}

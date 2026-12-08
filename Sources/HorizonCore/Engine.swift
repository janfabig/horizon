import Foundation

/// What the Mac reports about the user at one moment.
public struct Inputs: Sendable {
    /// Seconds since the last key press or mouse move.
    public var idleSeconds: Double
    public var typing: Bool
    /// Why a break would be unwelcome right now ("Call", "Video"), or nil.
    public var blocker: String?

    public init(idleSeconds: Double = 0, typing: Bool = false, blocker: String? = nil) {
        self.idleSeconds = idleSeconds
        self.typing = typing
        self.blocker = blocker
    }
}

public struct Break: Equatable, Sendable {
    public let startedAt: Date
    public let endsAt: Date
}

public enum Phase: Equatable, Sendable {
    case working
    case onBreak(Break)
    /// Paused by hand, until a time or until resumed.
    case paused(until: Date?)
}

/// What the app has to show after a step of the engine.
public enum Event: Equatable, Sendable {
    case breakStarted(Break)
    case breakEnded
}

public enum Status: Equatable, Sendable {
    case working(secondsLeft: Int)
    /// A break is held back, for the reason given.
    case waiting(String)
    case onBreak(secondsLeft: Int)
    case paused(until: Date?)
}

/// Decides when breaks start and end. It has no clock and no screen of its own: the app calls
/// `tick` about once a second and acts on the events it gets back.
public struct Engine: Sendable {
    /// Being away from keyboard and mouse this long counts as a rest: the work stretch starts over.
    static let restSeconds = 180.0

    public var settings: Settings
    public private(set) var phase = Phase.working

    private var waitingFor: String?
    /// Screen time since the last break or rest.
    private var active: TimeInterval = 0
    /// A due break does not start before this: the cooldown after a call or video.
    private var holdUntil: Date?
    private var lastTick: Date?

    public init(settings: Settings = Settings()) {
        self.settings = settings
    }

    // MARK: Stepping

    public mutating func tick(now: Date, inputs: Inputs) -> [Event] {
        let gap = max(0, lastTick.map { now.timeIntervalSince($0) } ?? 0)
        lastTick = now
        // No tick for this long means the Mac slept.
        let asleep = gap > 30

        switch phase {
        case .paused(let until):
            guard let until, now >= until else { return [] }
            resume()
        case .onBreak(let current):
            return now >= current.endsAt ? endBreak() : []
        case .working:
            break
        }

        waitingFor = inputs.blocker
        // During a video there is no input, yet the eyes are on the screen: that is not "away".
        let away = asleep || (inputs.blocker == nil && inputs.idleSeconds >= 60)
        let rest = if asleep { gap } else if away { inputs.idleSeconds } else { 0.0 }
        if rest >= Self.restSeconds { rested() }
        if away { return [] }

        active += gap
        if inputs.blocker != nil {
            holdUntil = now.addingTimeInterval(Double(settings.cooldownSeconds))
            return []
        }
        let left = secondsLeft(now)
        // Typing holds a due break back, for half a minute at most.
        return left <= 0 && !(inputs.typing && left > -30) ? startBreak(now: now) : []
    }

    // MARK: What the user can do

    public mutating func startBreak(now: Date) -> [Event] {
        if case .onBreak = phase { return [] }
        // The times are typed freely: a zero counts as one, or breaks would never stop coming.
        let current = Break(startedAt: now, endsAt: now.addingTimeInterval(Double(max(1, settings.breakSeconds))))
        phase = .onBreak(current)
        return [.breakStarted(current)]
    }

    public func canSkip(now: Date) -> Bool {
        switch settings.skipDifficulty {
        case .casual: return true
        case .hardcore: return false
        case .balanced:
            if case .onBreak(let current) = phase { return now.timeIntervalSince(current.startedAt) >= 5 }
            return true
        }
    }

    /// Ends the running break early, or drops the coming one.
    public mutating func skip(now: Date) -> [Event] {
        guard canSkip(now: now) else { return [] }
        if case .onBreak = phase { return endBreak() }
        if case .working = phase { rested() }
        return []
    }

    public mutating func pause(until: Date?) {
        guard case .working = phase else { return }
        phase = .paused(until: until)
    }

    /// A pause is a rest: the work stretch starts over.
    public mutating func resume() {
        guard case .paused = phase else { return }
        phase = .working
        rested()
    }

    // MARK: Reading the state

    public func status(now: Date) -> Status {
        switch phase {
        case .onBreak(let current):
            return .onBreak(secondsLeft: Int(max(0, current.endsAt.timeIntervalSince(now)).rounded(.up)))
        case .paused(let until):
            return .paused(until: until)
        case .working:
            if let waitingFor { return .waiting(waitingFor) }
            return .working(secondsLeft: Int(max(0, secondsLeft(now)).rounded(.up)))
        }
    }

    // MARK: Inside

    private func secondsLeft(_ now: Date) -> Double {
        max(Double(max(1, settings.workMinutes)) * 60 - active, holdUntil.map { $0.timeIntervalSince(now) } ?? -.infinity)
    }

    private mutating func endBreak() -> [Event] {
        phase = .working
        rested()
        return [.breakEnded]
    }

    /// The work stretch starts over.
    private mutating func rested() {
        active = 0
        holdUntil = nil
    }
}

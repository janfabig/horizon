import Foundation
import Testing
@testable import HorizonCore

/// A desk with a fake clock: time passes one second at a time, as in the app.
private struct Desk {
    var engine: Engine
    var now = Date(timeIntervalSince1970: 1_800_000_000)
    var events: [Event] = []

    init(_ change: (inout Settings) -> Void = { _ in }) {
        var settings = Settings()
        change(&settings)
        engine = Engine(settings: settings)
        _ = engine.tick(now: now, inputs: Inputs())
    }

    mutating func pass(_ seconds: Int, idle: Double = 0, typing: Bool = false, blocker: String? = nil) {
        for _ in 0..<seconds {
            now += 1
            events += engine.tick(now: now, inputs: Inputs(idleSeconds: idle, typing: typing, blocker: blocker))
        }
    }

    var onBreak: Bool {
        if case .onBreak = engine.phase { return true }
        return false
    }
}

@Suite("Breaks")
struct BreakTests {
    @Test("a break starts after the work stretch and ends by itself")
    func breakStartsAndEnds() {
        var desk = Desk()
        desk.pass(1199)
        #expect(!desk.onBreak)
        desk.pass(1)
        #expect(desk.onBreak)
        desk.pass(19)
        #expect(desk.onBreak)
        desk.pass(1)
        #expect(!desk.onBreak)
        #expect(desk.events.last == .breakEnded)
    }

    @Test("a time of zero counts as one: no endless or instant breaks")
    func zeroTimes() {
        var desk = Desk { $0.workMinutes = 0; $0.breakSeconds = 0 }
        desk.pass(59)
        #expect(desk.events.isEmpty)
        desk.pass(1)
        #expect(desk.onBreak)
        desk.pass(1)
        #expect(desk.events.count == 2)
    }

    @Test("the next break comes a full work stretch after the last one")
    func nextBreak() {
        var desk = Desk()
        desk.pass(1220)
        desk.pass(1199)
        #expect(!desk.onBreak)
        desk.pass(1)
        #expect(desk.onBreak)
    }

    @Test("typing holds a due break back for half a minute at most")
    func typing() {
        var desk = Desk()
        desk.pass(1199)
        desk.pass(30, typing: true)
        #expect(!desk.onBreak)
        desk.pass(1, typing: true)
        #expect(desk.onBreak)
    }

    @Test("pausing stops everything until resumed")
    func pause() {
        var desk = Desk()
        desk.engine.pause(until: nil)
        desk.pass(3000)
        #expect(desk.events.isEmpty)
        #expect(desk.engine.status(now: desk.now) == .paused(until: nil))
        desk.engine.resume()
        desk.pass(1200)
        #expect(desk.onBreak)
    }

    @Test("a pause by hand counts as a rest: the work stretch starts over")
    func pauseIsARest() {
        var desk = Desk()
        desk.pass(600)
        desk.engine.pause(until: nil)
        desk.pass(10)
        desk.engine.resume()
        desk.pass(1199)
        #expect(!desk.onBreak)
        desk.pass(1)
        #expect(desk.onBreak)
    }

    @Test("a timed pause ends by itself")
    func timedPause() {
        var desk = Desk()
        desk.engine.pause(until: desk.now + 600)
        desk.pass(599)
        #expect(desk.engine.phase != .working)
        desk.pass(1)
        #expect(desk.engine.phase == .working)
    }
}

@Suite("Being away")
struct AwayTests {
    @Test("time away from the keyboard is no screen time")
    func idleDoesNotCount() {
        var desk = Desk()
        desk.pass(600)
        desk.pass(120, idle: 100)
        desk.pass(599)
        #expect(!desk.onBreak)
        desk.pass(1)
        #expect(desk.onBreak)
    }

    @Test("a long absence counts as a rest: the work stretch starts over")
    func longIdleResets() {
        var desk = Desk()
        desk.pass(600)
        desk.pass(1, idle: 200)
        desk.pass(1199)
        #expect(!desk.onBreak)
        desk.pass(1)
        #expect(desk.onBreak)
    }

    @Test("sleep counts as a rest too")
    func sleep() {
        var desk = Desk()
        desk.pass(600)
        desk.now += 3600
        desk.pass(1)
        desk.pass(1199)
        #expect(!desk.onBreak)
        desk.pass(1)
        #expect(desk.onBreak)
    }
}

@Suite("Smart Pause")
struct SmartPauseTests {
    @Test("a call holds the break back, and a cooldown follows it")
    func callAndCooldown() {
        var desk = Desk()
        desk.pass(1300, blocker: "Call")
        #expect(!desk.onBreak)
        #expect(desk.engine.status(now: desk.now) == .waiting("Call"))
        desk.pass(59)
        #expect(!desk.onBreak)
        desk.pass(1)
        #expect(desk.onBreak)
    }

    @Test("a video is screen time, although nothing is typed")
    func videoIsScreenTime() {
        var desk = Desk()
        desk.pass(1300, idle: 1000, blocker: "Video")
        desk.pass(59)
        #expect(!desk.onBreak)
        desk.pass(1)
        #expect(desk.onBreak)
    }

    @Test("a short call long before the break changes nothing")
    func earlyCall() {
        var desk = Desk()
        desk.pass(300, blocker: "Call")
        desk.pass(899)
        #expect(!desk.onBreak)
        desk.pass(1)
        #expect(desk.onBreak)
    }
}

@Suite("Skipping")
struct SkipTests {
    @Test("hardcore allows no skip")
    func hardcore() {
        var desk = Desk { $0.skipDifficulty = .hardcore }
        desk.pass(1210)
        #expect(desk.engine.skip(now: desk.now).isEmpty)
        #expect(desk.onBreak)
    }

    @Test("balanced, the default, allows the skip once the break has run five seconds")
    func balanced() {
        var desk = Desk()
        desk.pass(1204)
        #expect(!desk.engine.canSkip(now: desk.now))
        desk.pass(1)
        #expect(desk.engine.skip(now: desk.now) == [.breakEnded])
        #expect(!desk.onBreak)
    }

    @Test("casual allows the skip at once")
    func casual() {
        var desk = Desk { $0.skipDifficulty = .casual }
        desk.pass(1200)
        #expect(desk.engine.skip(now: desk.now) == [.breakEnded])
    }

    @Test("skipping the coming break starts the work stretch over")
    func skipBeforeBreak() {
        var desk = Desk()
        desk.pass(1190)
        _ = desk.engine.skip(now: desk.now)
        desk.pass(1199)
        #expect(!desk.onBreak)
        desk.pass(1)
        #expect(desk.onBreak)
    }
}

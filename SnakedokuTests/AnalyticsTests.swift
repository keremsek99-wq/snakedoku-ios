import XCTest
@testable import Snakedoku

@MainActor
final class AnalyticsTests: XCTestCase {
    /// Unit tests must never send signals, whatever app id the build carries.
    func testOffUnderUnitTests() {
        Analytics.start()
        XCTAssertFalse(Analytics.isOn)
        Track.levelStarted(1, tier: "intro")   // no-op, must not crash
    }

    /// 1.3.1 event calls are safe with analytics off.
    func testNewEventsAreNoOpsUnderTests() {
        Track.levelCompleted(12, seconds: 40, moves: 9, needles: 1, tangles: 0, flawless: true)
        Track.levelFail(level: nil, spoolsLeft: 2)
        Track.levelRestart(level: 3, holes: 7)
        Track.hintUsed(level: 4, needlesLeft: 0)
        Track.needleBalanceZero(level: 4)
        Track.offerShown("needle_box", source: "level")
        Track.purchase("tapped", product: "noads")
        XCTAssertFalse(Analytics.isOn)
    }

    /// 1.5 retention events are safe with analytics off.
    func testRetentionEventsAreNoOpsUnderTests() {
        Track.goldThread(GoldThreadStep(before: 4, after: 5, needles: 2), level: 30)
        Track.goldThread(GoldThreadStep(before: 4, after: 0, needles: 0), level: 31)
        Track.goldThread(GoldThreadStep(before: 4, after: 4, needles: 0, held: true), level: 32)
        Track.spoolRestore("offered", level: 31, thread: 4)
        Track.teyelEarned(1, holding: 1)
        Track.teyelUsed(1, streak: 6)
        Track.hardIntroShown(level: 50)
        XCTAssertFalse(Analytics.isOn)
    }
}

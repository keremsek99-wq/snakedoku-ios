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
}

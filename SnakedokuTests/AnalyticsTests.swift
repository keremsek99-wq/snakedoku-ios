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

    /// Per-level events: every level of the onboarding funnel, then one in ten.
    func testLevelSampling() {
        XCTAssertTrue((1...30).allSatisfy(Track.sampled))
        XCTAssertFalse(Track.sampled(31))
        XCTAssertTrue(Track.sampled(40))
        XCTAssertEqual((31...1000).filter(Track.sampled).count, 97)
    }
}

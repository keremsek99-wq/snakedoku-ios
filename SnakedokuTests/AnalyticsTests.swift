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

    /// Per-level events: every level up to 100, then one in ten.
    func testLevelSampling() {
        XCTAssertTrue((1...100).allSatisfy(Track.sampled))
        XCTAssertFalse(Track.sampled(101))
        XCTAssertTrue(Track.sampled(110))
        XCTAssertEqual((101...1000).filter(Track.sampled).count, 90)
    }
}

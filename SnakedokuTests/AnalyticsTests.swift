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
}

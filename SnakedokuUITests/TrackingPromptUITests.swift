import XCTest

/// CI's App Tracking Transparency recording (App Review 2.1, 1.5.3). Runs on a freshly created
/// simulator, so Purl is a clean install and the tracking question is still open. The workflow
/// records the screen around this test; the screenshots below are kept as attachments.
///
/// Choice: TEST_RUNNER_ATT_CHOICE=allow taps "Allow"; anything else taps "Ask App Not to Track".
final class TrackingPromptUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testTrackingRequestOnFirstLaunch() throws {
        // The workflow starts the screen recording when this runner comes up; give the recorder a
        // few seconds so the video opens on the home screen and shows the launch itself.
        sleep(6)
        let app = XCUIApplication()
        app.launch()
        if !app.wait(for: .runningForeground, timeout: 30) {
            app.activate()
        }
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15), "Purl is not in the foreground")
        snap("01-launch")

        // The request is a system alert, owned by SpringBoard, about a second after the first screen.
        // It waits for no network answer. 45 s: first launches on CI's Intel simulators are slow.
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons["Allow"]
        let deny = springboard.buttons["Ask App Not to Track"]
        XCTAssertTrue(deny.waitForExistence(timeout: 45), "The App Tracking Transparency request did not appear")
        snap("02-att-request")

        let wantsAllow = ProcessInfo.processInfo.environment["ATT_CHOICE"] == "allow"
        (wantsAllow ? allow : deny).tap()
        XCTAssertTrue(deny.waitUntilGone(timeout: 10), "The request did not close after the tap")
        sleep(2)
        snap("03-after-answer")

        // The flow after the answer, as it continues for the player.
        sleep(6)
        snap("04-flow")
        sleep(6)
        XCTAssertEqual(app.state, .runningForeground)
    }

    private func snap(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

private extension XCUIElement {
    /// Waits until the element is gone. Own name: Xcode 16 added waitForNonExistence, older Xcode lacks it.
    func waitUntilGone(timeout: TimeInterval) -> Bool {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: self)
        return XCTWaiter().wait(for: [gone], timeout: timeout) == .completed
    }
}

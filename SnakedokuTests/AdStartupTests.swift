import XCTest
@testable import Snakedoku

/// 1.5.3: the tracking prompt comes on the first launch, after Google's consent step and
/// before the ad SDK (App Review, 30.12.2026, could not find it in 1.5.2).
final class AdStartupTests: XCTestCase {
    private func step(_ consentAsked: Bool, _ tracking: AdPolicy.TrackingConsent,
                      started: Bool = false) -> AdPolicy.StartupStep {
        AdPolicy.nextStartupStep(consentAsked: consentAsked, tracking: tracking, started: started)
    }

    /// A fresh install walks consent, then the tracking prompt, then the SDK. Nothing in the
    /// order depends on the session or on how far the player has come.
    func testAFreshInstallAsksConsentThenTrackingThenStartsAds() {
        XCTAssertEqual(step(false, .notDetermined), .updateConsent)
        XCTAssertEqual(step(true, .notDetermined), .askTracking)
        XCTAssertEqual(step(true, .denied), .startAds)
        XCTAssertEqual(step(true, .authorized), .startAds)
        XCTAssertEqual(step(true, .authorized, started: true), .done)
    }

    /// Offline, the consent request fails; the tracking prompt still comes.
    func testAFailedConsentRequestDoesNotHoldBackTheTrackingPrompt() {
        XCTAssertEqual(step(true, .notDetermined), .askTracking)
    }

    /// The SDK never starts while the tracking question is open.
    func testTheAdSDKNeverStartsBeforeTheTrackingAnswer() {
        for consentAsked in [false, true] {
            XCTAssertNotEqual(step(consentAsked, .notDetermined), .startAds)
        }
        XCTAssertFalse(AdPolicy.mayStartAds(tracking: .notDetermined))
        XCTAssertTrue(AdPolicy.mayStartAds(tracking: .denied))
        XCTAssertTrue(AdPolicy.mayStartAds(tracking: .authorized))
    }

    /// A player who already answered (or a device that restricts tracking) is not asked again.
    func testAnAnsweredPromptIsNotShownAgain() {
        XCTAssertNotEqual(step(true, .denied), .askTracking)
        XCTAssertNotEqual(step(true, .authorized), .askTracking)
    }

    /// iOS drops a dialog asked for at the wrong moment. On iPad the app can be active
    /// before its scene is in the foreground, so both are checked.
    func testThePromptWaitsForASettledForegroundScene() {
        XCTAssertTrue(AdPolicy.readyForSystemPrompt(appActive: true, sceneForegroundActive: true,
                                                    hasWindow: true, transitioning: false))
        XCTAssertFalse(AdPolicy.readyForSystemPrompt(appActive: false, sceneForegroundActive: true,
                                                     hasWindow: true, transitioning: false))
        XCTAssertFalse(AdPolicy.readyForSystemPrompt(appActive: true, sceneForegroundActive: false,
                                                     hasWindow: true, transitioning: false), "iPad: scene not yet active")
        XCTAssertFalse(AdPolicy.readyForSystemPrompt(appActive: true, sceneForegroundActive: true,
                                                     hasWindow: false, transitioning: false))
        XCTAssertFalse(AdPolicy.readyForSystemPrompt(appActive: true, sceneForegroundActive: true,
                                                     hasWindow: true, transitioning: true), "consent form still closing")
    }

    func testTheFirstScreenSettlesBeforeTheFirstDialog() {
        XCTAssertGreaterThanOrEqual(AdPolicy.promptSettleSeconds, 1.0)
        XCTAssertLessThanOrEqual(AdPolicy.promptSettleSeconds, 2.0)
    }

    /// The tracking prompt needs its purpose string (translations: InfoPlist.xcstrings, 7 languages).
    func testTheTrackingPurposeStringIsThere() throws {
        let text = Bundle.main.object(forInfoDictionaryKey: "NSUserTrackingUsageDescription") as? String
        XCTAssertFalse((text ?? "").trimmingCharacters(in: .whitespaces).isEmpty)
    }

    /// The first session still shows no interstitial; the questions moving earlier changes no ad rule.
    func testTheFirstLevelsStayFreeOfInterstitials() {
        let values = RemoteValues.current.clamped()
        for level in 1..<values.firstInterstitialLevel {
            XCTAssertFalse(AdPolicy.interstitialAllowed(level: level, noAds: false, secondsSinceLast: 10_000,
                                                        levelsSinceLast: 99, values: values), "level \(level)")
        }
    }
}

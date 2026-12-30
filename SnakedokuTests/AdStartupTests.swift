import XCTest
@testable import Snakedoku

/// 1.5.3: the tracking prompt comes on the first launch, first, before Google's consent step and
/// the ad SDK (App Review, 30.12.2026, could not find it in 1.5.2; CI the same day showed the prompt
/// waiting on a consent answer that never came).
final class AdStartupTests: XCTestCase {
    private func step(_ tracking: AdPolicy.TrackingConsent, consentAsked: Bool,
                      started: Bool = false) -> AdPolicy.StartupStep {
        AdPolicy.nextStartupStep(tracking: tracking, consentAsked: consentAsked, started: started)
    }

    /// A fresh install: the tracking prompt, then Google's consent step, then the SDK.
    func testAFreshInstallAsksTrackingFirstThenConsentThenStartsAds() {
        XCTAssertEqual(step(.notDetermined, consentAsked: false), .askTracking)
        XCTAssertEqual(step(.denied, consentAsked: false), .updateConsent)
        XCTAssertEqual(step(.denied, consentAsked: true), .startAds)
        XCTAssertEqual(step(.authorized, consentAsked: true), .startAds)
        XCTAssertEqual(step(.authorized, consentAsked: true, started: true), .done)
    }

    /// Nothing from Google comes before the tracking answer, whatever the consent state.
    func testGoogleIsNotAskedBeforeTheTrackingAnswer() {
        for consentAsked in [false, true] {
            XCTAssertEqual(step(.notDetermined, consentAsked: consentAsked), .askTracking)
        }
    }

    /// Google's consent request never answers (no network, a form that never loads): the tracking
    /// prompt is still shown, and the round still ends with the SDK start tried after the answer.
    @MainActor
    func testTrackingIsRequestedEvenWhenGoogleNeverAnswers() async {
        let host = FakeStartupHost(consentAnswer: nil)
        let began = Date()
        let end = await AdStartup.run(host, consentTimeout: 0.3)
        XCTAssertEqual(host.events, ["tracking", "consent", "startAds"])
        XCTAssertEqual(end, .startAds)
        XCTAssertEqual(host.trackingAtStart, .denied, "SDK start only after the tracking answer")
        XCTAssertLessThan(Date().timeIntervalSince(began), 3, "a silent Google does not hold the round open")
    }

    /// Google answers with an error (offline): same order, no wait for the timeout.
    @MainActor
    func testAFailedConsentRequestKeepsTheOrder() async {
        let host = FakeStartupHost(consentAnswer: false)
        _ = await AdStartup.run(host, consentTimeout: 30)
        XCTAssertEqual(host.events, ["tracking", "consent", "startAds"])
    }

    @MainActor
    func testTheConsentStepTimesOutWhenGoogleIsSilent() async {
        let silent = await AdStartup.consent(FakeStartupHost(consentAnswer: nil), timeout: 0.2)
        XCTAssertEqual(silent, .timedOut)
        let answered = await AdStartup.consent(FakeStartupHost(consentAnswer: true), timeout: 30)
        XCTAssertEqual(answered, .updated)
    }

    /// iOS did not show the prompt (app left the foreground): Google is not asked and the SDK
    /// stays off; the next foreground or level asks again.
    @MainActor
    func testAPromptIOSDroppedLeavesGoogleAndTheSDKUntouched() async {
        let host = FakeStartupHost(consentAnswer: true, trackingAnswer: .notDetermined)
        let end = await AdStartup.run(host, consentTimeout: 0.3)
        XCTAssertEqual(host.events, ["tracking"])
        XCTAssertEqual(end, .askTracking)
        XCTAssertFalse(host.isStarted)
    }

    /// A player who already answered is not asked again; consent and the SDK follow.
    @MainActor
    func testAnAnsweredPromptIsNotShownAgain() async {
        let host = FakeStartupHost(consentAnswer: true)
        host.trackingConsent = .authorized
        _ = await AdStartup.run(host, consentTimeout: 0.3)
        XCTAssertEqual(host.events, ["consent", "startAds"])
    }

    /// The SDK never starts while the tracking question is open.
    func testTheAdSDKNeverStartsBeforeTheTrackingAnswer() {
        for consentAsked in [false, true] {
            XCTAssertNotEqual(step(.notDetermined, consentAsked: consentAsked), .startAds)
        }
        XCTAssertFalse(AdPolicy.mayStartAds(tracking: .notDetermined))
        XCTAssertTrue(AdPolicy.mayStartAds(tracking: .denied))
        XCTAssertTrue(AdPolicy.mayStartAds(tracking: .authorized))
    }

    func testTheConsentWaitIsShort() {
        XCTAssertGreaterThanOrEqual(AdPolicy.consentTimeoutSeconds, 3)
        XCTAssertLessThanOrEqual(AdPolicy.consentTimeoutSeconds, 10)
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

/// Stands in for `Ads`: records what the startup round asked for, in order.
@MainActor
private final class FakeStartupHost: AdStartupHost {
    var trackingConsent: AdPolicy.TrackingConsent = .notDetermined
    private(set) var isStarted = false
    private(set) var events: [String] = []
    private(set) var trackingAtStart: AdPolicy.TrackingConsent?
    /// nil: Google never answers.
    private let consentAnswer: Bool?
    /// What the player picks; notDetermined: iOS did not show the prompt.
    private let trackingAnswer: AdPolicy.TrackingConsent

    init(consentAnswer: Bool?, trackingAnswer: AdPolicy.TrackingConsent = .denied) {
        self.consentAnswer = consentAnswer
        self.trackingAnswer = trackingAnswer
    }

    func requestTrackingIfNeeded() async -> Bool {
        events.append("tracking")
        trackingConsent = trackingAnswer
        return trackingConsent != .notDetermined
    }

    func requestConsent(_ done: @escaping @MainActor @Sendable (Bool) -> Void) {
        events.append("consent")
        if let consentAnswer { done(consentAnswer) }
    }

    func startIfAllowed() {
        events.append("startAds")
        trackingAtStart = trackingConsent
        isStarted = true
    }
}

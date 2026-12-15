import SwiftUI
import UIKit
import AppTrackingTransparency
@preconcurrency import GoogleMobileAds
import UserMessagingPlatform

/// Google AdMob: consent first (UMP, shown where the law asks for it), then the
/// iOS tracking prompt, then the SDK. The SDK does not start until that decision is in.
/// 1.3.1: nothing is asked in the player's first session (`PlaySession`). From the
/// second session the questions come when ads are actually near: the player has
/// reached the level before the first interstitial, or taps "watch an ad".
/// Allow uses personalized ads. Don't Allow uses non-personalized ads only.
/// Rewarded ads for needles; interstitials after the patch card, on Next
/// (rules in `AdPolicy`).
/// This is the only file that imports the Google SDKs.
@MainActor
final class Ads: NSObject, ObservableObject, FullScreenContentDelegate {
    static let shared = Ads()

    /// How a rewarded ad ended. `unavailable`: nothing loaded (offline, no fill, expired).
    enum RewardedResult: String {
        case earned, closed, unavailable
    }

    @Published private(set) var rewardedReady = false
    @Published private(set) var privacyOptionsRequired = false

    /// Set by the game screen; an interstitial never shows anywhere else.
    var gameOnScreen = false

    private var rewarded: RewardedAd?
    private var interstitial: InterstitialAd?
    private var rewardedLoadedAt = Date.distantPast
    private var interstitialLoadedAt = Date.distantPast
    private var interstitialWanted = false
    private var started = false
    private var preparing = false
    /// True once this launch has a tracking decision (Allow, Don't Allow, or restricted).
    /// Stays false when the prompt could not be shown, so the next foreground retries.
    private var trackingDecided = false
    /// True after a consent-info refresh succeeded this launch. A network failure stays false and retries.
    private var consentUpdated = false
    /// Last full-screen ad (interstitial or rewarded). Counts from launch, so a
    /// session never opens with an interstitial.
    private var lastFullScreenAd = Date()
    /// Solved levels since the last interstitial (this session).
    private var levelsSinceInterstitial = 0
    private var rewardEarned = false
    private var onRewardedDone: ((RewardedResult) -> Void)?
    private var onInterstitialDone: (() -> Void)?
    /// The player's furthest level, for when the questions may come.
    private weak var progress: ProgressStore?
    /// The player tapped "watch an ad" this launch.
    private var adRequestedByPlayer = false

    func attach(_ progress: ProgressStore) {
        self.progress = progress
    }

    /// Whether the consent form and tracking prompt may be shown now.
    var mayAsk: Bool {
        guard !PlaySession.isFirst else { return false }
        if adRequestedByPlayer { return true }
        let reached = progress?.data.level ?? 1
        return reached >= AdPolicy.firstInterstitialLevel - 1
    }

    private override init() {
        super.init()
        // Ads kept in memory while the app slept may have expired.
        NotificationCenter.default.addObserver(forName: UIApplication.willEnterForegroundNotification,
                                               object: nil, queue: .main) { _ in
            Task { @MainActor in Ads.shared.refreshIfStale() }
        }
    }

    private var rewardedUnit: String {
        Ads.isTestFlight ? Ads.testRewardedUnit : Ads.infoString("PurlRewardedUnit")
    }
    private var interstitialUnit: String {
        Ads.isTestFlight ? Ads.testInterstitialUnit : Ads.infoString("PurlInterstitialUnit")
    }

    /// Google's public demo units. TestFlight testers see these instead of real
    /// ads, so taps during testing never count as invalid traffic on the account.
    static let testRewardedUnit = "ca-app-pub-3940256099942544/1712485313"
    static let testInterstitialUnit = "ca-app-pub-3940256099942544/4411468910"

    /// TestFlight installs carry a sandbox receipt; App Store installs do not.
    static var isTestFlight: Bool {
        Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
    }

    static var isTestBuild: Bool {
        #if DEBUG
        return true
        #else
        return isTestFlight
        #endif
    }

    /// Ads are on when ad unit IDs are configured.
    var configured: Bool { !rewardedUnit.isEmpty }

    private static func infoString(_ key: String) -> String {
        (Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "")
            .trimmingCharacters(in: .whitespaces)
    }

    static var screenshotMode: Bool {
        #if DEBUG
        return UserDefaults.standard.string(forKey: "seedState") != nil
        #else
        return false
        #endif
    }

    /// Unit tests launch the app as the test host. The tracking prompt and the ad SDK stay out of that.
    static var runningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    /// Asks for consent (where needed) and tracking once the app is active, then loads ads.
    /// Safe to call again: a prompt that could not be shown is retried, and a started SDK is left alone.
    func prepareIfNeeded() {
        guard configured, !started, !preparing, !Ads.screenshotMode, !Ads.runningTests, mayAsk else { return }
        preparing = true
        Task { await self.prepare() }
    }

    private func prepare() async {
        defer { preparing = false }
        // The system dialog is dropped unless a screen is up and the app is active.
        // A call during launch returns without showing anything.
        guard await waitUntilReadyForPrompt() else { return }
        if !consentUpdated {
            consentUpdated = await updateConsent()
        }
        if !trackingDecided {
            trackingDecided = await requestTrackingIfNeeded()
        }
        // No ad request until the player has answered the tracking prompt.
        guard trackingDecided else { return }
        startIfAllowed()
    }

    /// Active, with a view controller, so a consent form has somewhere to land.
    private func waitUntilReadyForPrompt() async -> Bool {
        for _ in 0..<50 {
            if UIApplication.shared.applicationState == .active, Ads.topViewController() != nil {
                return true
            }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        return UIApplication.shared.applicationState == .active
    }

    /// Returns true when Google's consent info was refreshed. The form shows only where it is required.
    private func updateConsent() async -> Bool {
        await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters()) { error in
                Task { @MainActor in
                    if error == nil {
                        try? await ConsentForm.loadAndPresentIfRequired(from: Ads.topViewController())
                    }
                    self.privacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
                    continuation.resume(returning: error == nil)
                }
            }
        }
    }

    /// The player chose a rewarded ad: from the second session on, the questions may come now.
    /// Returns false in the first session, where the caller gives the reward without an ad.
    @discardableResult
    func playerWantsRewarded() -> Bool {
        guard !PlaySession.isFirst else { return false }
        adRequestedByPlayer = true
        prepareIfNeeded()
        return true
    }

    /// Whether the SDK is running (a decision was made and ads can load).
    var isStarted: Bool { started }

    /// Called whenever a level opens: loads an interstitial only when one can come
    /// soon, and swaps out ads that have sat in memory for too long.
    func levelOpened(_ level: Int, noAds: Bool) {
        interstitialWanted = AdPolicy.preloadsInterstitial(level: level, noAds: noAds)
        if !interstitialWanted { interstitial = nil }
        refreshIfStale()
        if interstitialWanted { Task { await loadInterstitial() } }
    }

    /// Shows the system tracking prompt once, after the first screen has settled.
    /// Returns false when the prompt could not be shown, so the caller does not start AdMob.
    private func requestTrackingIfNeeded() async -> Bool {
        if trackingConsent != .notDetermined { return true }
        // One second after the app is active. The same turn as launch does not present the dialog.
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        guard UIApplication.shared.applicationState == .active else { return false }
        guard trackingConsent == .notDetermined else { return true }
        let status = await ATTrackingManager.requestTrackingAuthorization()
        return status != .notDetermined
    }

    private var trackingConsent: AdPolicy.TrackingConsent {
        switch ATTrackingManager.trackingAuthorizationStatus {
        case .authorized: return .authorized
        case .notDetermined: return .notDetermined
        case .denied, .restricted: return .denied
        @unknown default: return .denied
        }
    }

    private func startIfAllowed() {
        guard !started, ConsentInformation.shared.canRequestAds else { return }
        guard AdPolicy.mayStartAds(tracking: trackingConsent) else { return }
        started = true
        // A cozy game for every age: only G-rated ads (1.3). Costs some fill, keeps the tone.
        MobileAds.shared.requestConfiguration.maxAdContentRating = .general
        // Debug and TestFlight builds: the team's devices are AdMob test devices.
        if Ads.isTestBuild {
            MobileAds.shared.requestConfiguration.testDeviceIdentifiers = AdTestDevices.identifiers
        }
        applyPersonalization()
        MobileAds.shared.start()
        Task {
            await loadRewarded()
            await loadInterstitial()
        }
    }

    /// Personalized ads only after Allow. Otherwise non-personalized requests, and no
    /// publisher first-party id (that id is AdMob's cross-session personalization).
    private func applyPersonalization() {
        let personalized = AdPolicy.allowsPersonalizedAds(tracking: trackingConsent)
        MobileAds.shared.requestConfiguration.setPublisherFirstPartyIDEnabled(personalized)
    }

    private func adRequest() -> Request {
        applyPersonalization()
        let request = Request()
        guard !AdPolicy.allowsPersonalizedAds(tracking: trackingConsent) else { return request }
        let extras = Extras()
        extras.additionalParameters = ["npa": "1"]
        request.register(extras)
        return request
    }

    /// Google counts an ad as expired an hour after loading: drop stale ones, load fresh.
    func refreshIfStale() {
        if rewarded != nil, !AdPolicy.isFresh(loadedAt: rewardedLoadedAt) {
            rewarded = nil
            rewardedReady = false
            Task { await loadRewarded() }
        }
        if interstitial != nil, !AdPolicy.isFresh(loadedAt: interstitialLoadedAt) {
            interstitial = nil
            Task { await loadInterstitial() }
        }
    }

    private func loadRewarded() async {
        guard started, rewarded == nil, !rewardedUnit.isEmpty else { return }
        do {
            let ad = try await RewardedAd.load(with: rewardedUnit, request: adRequest())
            ad.fullScreenContentDelegate = self
            rewarded = ad
            rewardedLoadedAt = Date()
            rewardedReady = true
        } catch {
            rewardedReady = false
        }
    }

    private func loadInterstitial() async {
        guard started, interstitialWanted, interstitial == nil, !interstitialUnit.isEmpty else { return }
        do {
            let ad = try await InterstitialAd.load(with: interstitialUnit, request: adRequest())
            ad.fullScreenContentDelegate = self
            interstitial = ad
            interstitialLoadedAt = Date()
        } catch {
            interstitial = nil
        }
    }

    /// Shows a rewarded ad; `completion(.earned)` only when the reward was earned.
    func showRewarded(completion: @escaping (RewardedResult) -> Void) {
        refreshIfStale()
        guard let ad = rewarded, let top = Ads.topViewController() else {
            completion(.unavailable)
            Task { await loadRewarded() }
            return
        }
        rewardEarned = false
        onRewardedDone = completion
        ad.present(from: top) {
            Task { @MainActor in Ads.shared.rewardEarned = true }
        }
    }

    /// Whether the next `interstitialThen` for this level would present an ad.
    /// Does not present, and does not advance the solved-level counter.
    func interstitialWouldShow(level: Int, noAds: Bool) -> Bool {
        let since = Date().timeIntervalSince(lastFullScreenAd)
        guard AdPolicy.interstitialAllowed(level: level, noAds: noAds, secondsSinceLast: since,
                                           levelsSinceLast: levelsSinceInterstitial + 1),
              gameOnScreen,
              UIApplication.shared.applicationState == .active,
              interstitial != nil,
              AdPolicy.isFresh(loadedAt: interstitialLoadedAt),
              Ads.topViewController() != nil else { return false }
        return true
    }

    /// After a solved level, before its patch card: maybe an interstitial, then `next`.
    func interstitialThen(level: Int, noAds: Bool, _ next: @escaping () -> Void) {
        levelsSinceInterstitial += 1
        let since = Date().timeIntervalSince(lastFullScreenAd)
        guard AdPolicy.interstitialAllowed(level: level, noAds: noAds, secondsSinceLast: since,
                                           levelsSinceLast: levelsSinceInterstitial),
              gameOnScreen, UIApplication.shared.applicationState == .active else {
            next()
            return
        }
        refreshIfStale()
        guard let ad = interstitial, let top = Ads.topViewController() else {
            if configured && started { Track.interstitial(level: level, result: "unavailable") }
            next()
            return
        }
        Track.interstitial(level: level, result: "shown")
        NoAdsOffer.countInterstitial()
        onInterstitialDone = next
        ad.present(from: top)
    }

    /// Re-opens Google's consent form where it applies (EEA, UK, Switzerland).
    /// Elsewhere there is no form; `fallback` then explains the iOS tracking switch.
    func openPrivacyChoices(fallback: @escaping () -> Void) {
        Task {
            if ConsentInformation.shared.privacyOptionsRequirementStatus == .required {
                do {
                    try await ConsentForm.presentPrivacyOptionsForm(from: Ads.topViewController())
                    return
                } catch {}
            }
            fallback()
        }
    }

    // MARK: - FullScreenContentDelegate

    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        finish(ad)
    }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        finish(ad)
    }

    private func finish(_ ad: FullScreenPresentingAd) {
        if (ad as AnyObject) === rewarded {
            rewarded = nil
            rewardedReady = false
            // A rewarded ad also counts as an ad break for the interstitial clock.
            lastFullScreenAd = Date()
            let done = onRewardedDone
            onRewardedDone = nil
            let earned = rewardEarned
            // The reward callback can land just before or after the dismiss.
            Task {
                try? await Task.sleep(nanoseconds: 150_000_000)
                done?(earned || self.rewardEarned ? .earned : .closed)
            }
            Task { await loadRewarded() }
        } else {
            interstitial = nil
            lastFullScreenAd = Date()
            levelsSinceInterstitial = 0
            let done = onInterstitialDone
            onInterstitialDone = nil
            done?()
            Task { await loadInterstitial() }
        }
    }

    // MARK: - Presenting

    static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}

/// AdMob test device IDs (hashed IDs from the SDK's console log, one per team device).
/// Used in Debug and TestFlight builds only. Simulators are always test devices.
enum AdTestDevices {
    static let identifiers: [String] = [
        // Added when Kerem sends them.
    ]
}

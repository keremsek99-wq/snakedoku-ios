import SwiftUI
import UIKit
import AppTrackingTransparency
@preconcurrency import GoogleMobileAds
import UserMessagingPlatform

/// Google AdMob: consent first (UMP, shown where the law asks for it), then the
/// iOS tracking prompt, then the SDK. Rewarded ads for a fresh spool or needles;
/// interstitials after a solved level, before its patch card (rules in `AdPolicy`).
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
    /// Last full-screen ad (interstitial or rewarded). Counts from launch, so a
    /// session never opens with an interstitial.
    private var lastFullScreenAd = Date()
    /// Solved levels since the last interstitial (this session).
    private var levelsSinceInterstitial = 0
    private var rewardEarned = false
    private var onRewardedDone: ((RewardedResult) -> Void)?
    private var onInterstitialDone: (() -> Void)?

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

    /// Asks for consent (where needed) and tracking once, then loads ads.
    func prepareIfNeeded() {
        guard configured, !started, !preparing, !Ads.screenshotMode else { return }
        preparing = true
        // Consent given in an earlier session may already allow ads.
        startIfAllowed()
        let parameters = RequestParameters()
        ConsentInformation.shared.requestConsentInfoUpdate(with: parameters) { error in
            Task { @MainActor in
                if error == nil {
                    try? await ConsentForm.loadAndPresentIfRequired(from: Ads.topViewController())
                }
                self.privacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
                await self.requestTracking()
                self.startIfAllowed()
                self.preparing = false
            }
        }
    }

    /// Called whenever a level opens: loads an interstitial only when one can come
    /// soon, and swaps out ads that have sat in memory for too long.
    func levelOpened(_ level: Int, noAds: Bool) {
        interstitialWanted = AdPolicy.preloadsInterstitial(level: level, noAds: noAds)
        if !interstitialWanted { interstitial = nil }
        refreshIfStale()
        if interstitialWanted { Task { await loadInterstitial() } }
    }

    private func requestTracking() async {
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
        _ = await ATTrackingManager.requestTrackingAuthorization()
    }

    private func startIfAllowed() {
        guard !started, ConsentInformation.shared.canRequestAds else { return }
        started = true
        // A cozy game for every age: only G-rated ads (1.3). Costs some fill, keeps the tone.
        MobileAds.shared.requestConfiguration.maxAdContentRating = .general
        MobileAds.shared.start()
        Task {
            await loadRewarded()
            await loadInterstitial()
        }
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
            let ad = try await RewardedAd.load(with: rewardedUnit, request: Request())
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
            let ad = try await InterstitialAd.load(with: interstitialUnit, request: Request())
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

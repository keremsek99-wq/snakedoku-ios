import SwiftUI
import UIKit
import AppTrackingTransparency
@preconcurrency import GoogleMobileAds
import UserMessagingPlatform

/// Google AdMob: consent first (UMP, shown where the law asks for it), then the
/// iOS tracking prompt, then the SDK. Rewarded ads for a fresh spool or needles;
/// interstitials between levels from level 11, at most one every two minutes.
/// This is the only file that imports the Google SDKs.
@MainActor
final class Ads: NSObject, ObservableObject, FullScreenContentDelegate {
    static let shared = Ads()

    @Published private(set) var rewardedReady = false
    @Published private(set) var privacyOptionsRequired = false

    private var rewarded: RewardedAd?
    private var interstitial: InterstitialAd?
    private var started = false
    private var preparing = false
    /// Counts from launch, so a session never opens with an interstitial.
    private var lastInterstitial = Date()
    private var rewardEarned = false
    private var onRewardedDone: ((Bool) -> Void)?
    private var onInterstitialDone: (() -> Void)?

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

    private func requestTracking() async {
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
        _ = await ATTrackingManager.requestTrackingAuthorization()
    }

    private func startIfAllowed() {
        guard !started, ConsentInformation.shared.canRequestAds else { return }
        started = true
        MobileAds.shared.start()
        Task {
            await loadRewarded()
            await loadInterstitial()
        }
    }

    private func loadRewarded() async {
        guard started, rewarded == nil, !rewardedUnit.isEmpty else { return }
        do {
            let ad = try await RewardedAd.load(with: rewardedUnit, request: Request())
            ad.fullScreenContentDelegate = self
            rewarded = ad
            rewardedReady = true
        } catch {
            rewardedReady = false
        }
    }

    private func loadInterstitial() async {
        guard started, interstitial == nil, !interstitialUnit.isEmpty else { return }
        do {
            let ad = try await InterstitialAd.load(with: interstitialUnit, request: Request())
            ad.fullScreenContentDelegate = self
            interstitial = ad
        } catch {
            interstitial = nil
        }
    }

    /// Shows a rewarded ad; `completion(true)` only when the reward was earned.
    func showRewarded(completion: @escaping (Bool) -> Void) {
        guard let ad = rewarded, let top = Ads.topViewController() else {
            completion(false)
            Task { await loadRewarded() }
            return
        }
        rewardEarned = false
        onRewardedDone = completion
        ad.present(from: top) {
            Task { @MainActor in Ads.shared.rewardEarned = true }
        }
    }

    /// Between levels: maybe an interstitial, then `next`.
    func interstitialThen(level: Int, noAds: Bool, _ next: @escaping () -> Void) {
        let since = Date().timeIntervalSince(lastInterstitial)
        guard AdPolicy.interstitialAllowed(level: level, noAds: noAds, secondsSinceLast: since),
              let ad = interstitial, let top = Ads.topViewController() else {
            next()
            return
        }
        onInterstitialDone = next
        Track.interstitialShown(afterLevel: level)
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
            let done = onRewardedDone
            onRewardedDone = nil
            let earned = rewardEarned
            // The reward callback can land just before or after the dismiss.
            Task {
                try? await Task.sleep(nanoseconds: 150_000_000)
                done?(earned || self.rewardEarned)
            }
            Task { await loadRewarded() }
        } else {
            interstitial = nil
            lastInterstitial = Date()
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

import Foundation
import TelemetryDeck

/// Anonymous gameplay analytics (TelemetryDeck). The only file that imports the SDK.
///
/// Sends game events only: level numbers, times, needle and spool counts. No names,
/// no free text, nothing typed by the player. The user id is hashed on the device and
/// again on TelemetryDeck's side. Off when no app id is configured, in CI screenshot
/// runs and under unit tests; Debug builds are marked as test signals by the SDK.
@MainActor
enum Analytics {
    private(set) static var isOn = false

    static func start() {
        guard !isOn, !Ads.screenshotMode, !runningTests, let appID else { return }
        TelemetryDeck.initialize(config: TelemetryDeck.Config(appID: appID))
        isOn = true
    }

    static func signal(_ name: String, _ parameters: [String: String] = [:]) {
        guard isOn else { return }
        TelemetryDeck.signal(name, parameters: parameters)
    }

    /// The app id from Info.plist (build setting TELEMETRYDECK_APP_ID); nil when unset.
    nonisolated static var appID: String? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "PurlTelemetryAppID") as? String else { return nil }
        let id = raw.trimmingCharacters(in: .whitespaces)
        return id.isEmpty || id.hasPrefix("$(") ? nil : id
    }

    private static var runningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }
}

/// Signal names and parameters in one place, so the dashboard queries stay stable.
@MainActor
enum Track {
    static func levelStarted(_ level: Int, tier: String) {
        Analytics.signal("Level.started", ["level": "\(level)", "tier": tier])
    }

    static func levelCompleted(_ level: Int, seconds: Int, needles: Int, tangles: Int) {
        Analytics.signal("Level.completed", ["level": "\(level)", "seconds": "\(seconds)",
                                             "needles": "\(needles)", "tangles": "\(tangles)"])
    }

    static func tangled(level: Int?, spoolsLeft: Int) {
        Analytics.signal("Level.tangled", ["level": level.map(String.init) ?? "daily", "spoolsLeft": "\(spoolsLeft)"])
    }

    /// choice: ad, spare, retry
    static func outOfSpools(level: Int, choice: String) {
        Analytics.signal("Level.outOfSpools", ["level": "\(level)", "choice": choice])
    }

    static func needleUsed(level: Int?) {
        Analytics.signal("Needle.used", ["level": level.map(String.init) ?? "daily"])
    }

    static func needleBoxEmpty(level: Int?) {
        Analytics.signal("Needle.boxEmpty", ["level": level.map(String.init) ?? "daily"])
    }

    static func dailyCompleted(seconds: Int, needles: Int, streak: Int) {
        Analytics.signal("Daily.completed", ["seconds": "\(seconds)", "needles": "\(needles)", "streak": "\(streak)"])
    }

    static func chapterCompleted(_ chapter: Int) {
        Analytics.signal("Chapter.completed", ["chapter": "\(chapter)"])
    }

    static func memoryViewed(chapter: Int, skipped: Bool) {
        Analytics.signal("Memory.viewed", ["chapter": "\(chapter)", "skipped": skipped ? "true" : "false"])
    }

    /// reward: spool, needles · result: earned, closed, unavailable
    static func rewardedAd(reward: String, result: String) {
        Analytics.signal("Ad.rewarded", ["reward": reward, "result": result])
    }

    static func interstitialShown(afterLevel level: Int) {
        Analytics.signal("Ad.interstitial", ["level": "\(level)"])
    }

    /// step: opened, bought, failed, restored, notFound
    static func noAds(_ step: String) {
        Analytics.signal("Purchase.noAds", ["step": step])
    }

    static func reminderAnswered(accepted: Bool) {
        Analytics.signal("Reminder.answered", ["accepted": accepted ? "true" : "false"])
    }
}

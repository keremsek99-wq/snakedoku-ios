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
///
/// Budget: TelemetryDeck's free plan counts every event, so the chatty per-level
/// events (start, finish, tangle, needle, undo) go out for the first 100 levels, where
/// the onboarding funnel and the early difficulty curve live, and for every 10th level
/// after that. Rare, decisive
/// events (out of spools, empty needle box, daily, chapter, purchase) always go out.
@MainActor
enum Track {
    nonisolated static let funnelLevels = 100

    nonisolated static func sampled(_ level: Int) -> Bool {
        level <= funnelLevels || level % 10 == 0
    }

    static func levelStarted(_ level: Int, tier: String) {
        guard sampled(level) else { return }
        Analytics.signal("Level.started", ["level": "\(level)", "tier": tier])
    }

    /// flawless: finished with all three spools (gold stitch).
    static func levelCompleted(_ level: Int, seconds: Int, needles: Int, tangles: Int, flawless: Bool) {
        guard sampled(level) else { return }
        Analytics.signal("Level.completed", ["level": "\(level)", "seconds": "\(seconds)",
                                             "needles": "\(needles)", "tangles": "\(tangles)",
                                             "flawless": flawless ? "yes" : "no"])
    }

    /// Daily tangles are left out; the daily's needle count travels with Daily.completed.
    static func tangled(level: Int?, spoolsLeft: Int) {
        guard let level, sampled(level) else { return }
        Analytics.signal("Level.tangled", ["level": "\(level)", "spoolsLeft": "\(spoolsLeft)"])
    }

    /// holes: change in line length. Negative: Undo took back a drag or a hint;
    /// positive: it brought back a line that was cut or restarted.
    static func undo(level: Int?, holes: Int) {
        guard let level, sampled(level) else { return }
        Analytics.signal("Board.undo", ["level": "\(level)", "holes": "\(holes)"])
    }

    static func needleUsed(level: Int?) {
        guard let level, sampled(level) else { return }
        Analytics.signal("Needle.used", ["level": "\(level)"])
    }

    static func needleBoxEmpty(level: Int?) {
        Analytics.signal("Needle.boxEmpty", ["level": level.map(String.init) ?? "daily"])
    }

    /// A No Ads owner opened a needle box without an ad. left: free boxes still open today.
    static func freeNeedleBox(left: Int) {
        Analytics.signal("Needle.freeBox", ["left": "\(left)"])
    }

    /// A missed day stitched later from the album (1.3).
    static func dailyLate(seconds: Int, needles: Int) {
        Analytics.signal("Daily.late", ["seconds": "\(seconds)", "needles": "\(needles)"])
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

    /// After a solved level, when the rules allow one. result: shown, unavailable (nothing
    /// loaded). Sampled like the per-level events.
    static func interstitial(level: Int, result: String) {
        guard sampled(level) else { return }
        Analytics.signal("Ad.interstitial", ["level": "\(level)", "result": result])
    }

    /// step: offered, opened, bought, failed, restored, notFound
    /// source (opened only): patch, offer, settings
    /// step: tapped, bought, failed; pack: 10, 30, 80.
    static func needlePack(_ step: String, pack: String) {
        Analytics.signal("Purchase.needles", ["step": step, "pack": pack])
    }

    static func noAds(_ step: String, source: String? = nil) {
        var parameters = ["step": step]
        if let source { parameters["source"] = source }
        Analytics.signal("Purchase.noAds", parameters)
    }

    static func collectionOpened(tab: String, owned: Int) {
        Analytics.signal("Collection.opened", ["tab": tab, "owned": "\(owned)"])
    }

    static func collectionUnlocked(_ items: [String]) {
        for item in items { Analytics.signal("Collection.unlocked", ["item": item]) }
    }

    static func collectionEquipped(_ item: String) {
        Analytics.signal("Collection.equipped", ["item": item])
    }

    static func reminderAnswered(accepted: Bool) {
        Analytics.signal("Reminder.answered", ["accepted": accepted ? "true" : "false"])
    }

    /// A pin found while playing (1.3).
    static func badgeEarned(_ id: String) {
        Analytics.signal("Badge.earned", ["badge": id, "secret": Badges.find(id)?.isSecret == true ? "true" : "false"])
    }

    /// Pins an earlier version's progress already earned, found at launch.
    static func badgesBackfilled(_ count: Int) {
        Analytics.signal("Badge.backfilled", ["count": "\(count)"])
    }
}

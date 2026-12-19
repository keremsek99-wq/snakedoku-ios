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
/// 1.3.1 event set (snake_case, every level, no sampling: at today's volume the
/// free plan has room, and D1/D7 and "last level played" need every level):
/// level_start, level_complete, level_fail, level_restart, hint_used,
/// needle_balance_zero, ad_interstitial_shown, ad_rewarded_completed, offer_shown,
/// purchase. How to read them: docs/analytics.md.
/// `level` is the level number, or "daily" for the daily patch.
@MainActor
enum Track {
    private static func levelName(_ level: Int?) -> String {
        level.map(String.init) ?? "daily"
    }

    /// kind: Puzzle.kindLabel (1.4 rhythm: hard, breather, teach-thimble, ...).
    static func levelStarted(_ level: Int, tier: String, kind: String = "regular") {
        Analytics.signal("level_start", ["level": "\(level)", "tier": tier, "kind": kind])
    }

    /// seconds: start to last hole · moves: finished drags and cuts · needles: hints used ·
    /// flawless: all three spools kept (gold stitch).
    static func levelCompleted(_ level: Int, seconds: Int, moves: Int, needles: Int, tangles: Int, flawless: Bool,
                               kind: String = "regular") {
        Analytics.signal("level_complete", ["level": "\(level)", "seconds": "\(seconds)", "moves": "\(moves)",
                                            "needles": "\(needles)", "tangles": "\(tangles)",
                                            "flawless": flawless ? "yes" : "no", "kind": kind])
    }

    /// Purl has no game over: a fail is a tangle (a dead end that costs a spool).
    static func levelFail(level: Int?, spoolsLeft: Int, kind: String = "regular") {
        Analytics.signal("level_fail", ["level": levelName(level), "spoolsLeft": "\(spoolsLeft)", "kind": kind])
    }

    /// holes: how long the line was when the player started over.
    static func levelRestart(level: Int?, holes: Int, kind: String = "regular") {
        Analytics.signal("level_restart", ["level": levelName(level), "holes": "\(holes)", "kind": kind])
    }

    static func hintUsed(level: Int?, needlesLeft: Int) {
        Analytics.signal("hint_used", ["level": levelName(level), "needlesLeft": "\(needlesLeft)"])
    }

    /// The yarn knocked into a thimble (1.4). Many knocks on a teach level = the lesson isn't landing.
    static func thimbleBump(level: Int?) {
        Analytics.signal("Board.thimbleBump", ["level": levelName(level)])
    }

    /// The last needle was just used.
    static func needleBalanceZero(level: Int?) {
        Analytics.signal("needle_balance_zero", ["level": levelName(level)])
    }

    /// holes: change in line length. Negative: Undo took back a drag or a hint;
    /// positive: it brought back a line that was cut or restarted.
    static func undo(level: Int?, holes: Int) {
        guard let level else { return }
        Analytics.signal("Board.undo", ["level": "\(level)", "holes": "\(holes)"])
    }

    /// A No Ads owner (or a first-session player) opened a needle box without an ad.
    /// left: free boxes still open today.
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

    // MARK: 1.5 retention

    /// A first solve moved the gold thread: grew (with any needles it paid) or snapped.
    static func goldThread(_ step: GoldThreadStep, level: Int) {
        if step.grew {
            Analytics.signal("gold_thread_grew", ["length": "\(step.after)", "needles": "\(step.needles)", "level": levelName(level)])
        } else if step.held {
            Analytics.signal("gold_thread_held", ["length": "\(step.before)", "level": levelName(level)])
        } else if step.snapped {
            Analytics.signal("gold_thread_snapped", ["length": "\(step.before)", "level": levelName(level)])
        }
    }

    static func teyelEarned(_ count: Int, holding: Int) {
        Analytics.signal("teyel_earned", ["count": "\(count)", "holding": "\(holding)"])
    }

    static func teyelUsed(_ count: Int, streak: Int) {
        Analytics.signal("teyel_used", ["count": "\(count)", "streak": "\(streak)"])
    }

    /// The rewarded ad offered after a tangle that would cut the gold thread (1.5).
    static func spoolRestore(_ result: String, level: Int, thread: Int) {
        Analytics.signal("spool_restore", ["result": result, "level": levelName(level), "thread": "\(thread)"])
    }

    static func hardIntroShown(level: Int) {
        Analytics.signal("hard_intro_shown", ["level": levelName(level)])
    }

    static func chapterCompleted(_ chapter: Int) {
        Analytics.signal("Chapter.completed", ["chapter": "\(chapter)"])
    }

    static func memoryViewed(chapter: Int, skipped: Bool) {
        Analytics.signal("Memory.viewed", ["chapter": "\(chapter)", "skipped": skipped ? "true" : "false"])
    }

    /// reward: needles · result: earned, free (ads off), closed, unavailable.
    /// Earned and free go out as ad_rewarded_completed, the rest as ad_rewarded_skipped.
    static func rewardedAd(reward: String, result: String) {
        if result == "earned" || result == "free" {
            Analytics.signal("ad_rewarded_completed", ["reward": reward, "free": result == "free" ? "yes" : "no"])
        } else {
            Analytics.signal("ad_rewarded_skipped", ["reward": reward, "result": result])
        }
    }

    /// After a patch card's Next, when the rules allow one. result: shown, unavailable.
    static func interstitial(level: Int, result: String) {
        if result == "shown" {
            Analytics.signal("ad_interstitial_shown", ["level": "\(level)"])
        } else {
            Analytics.signal("ad_interstitial_unavailable", ["level": "\(level)"])
        }
    }

    /// offer: noads, needle_box, needle_offer · source: patch, settings, level, daily, ...
    static func offerShown(_ offer: String, source: String) {
        Analytics.signal("offer_shown", ["offer": offer, "source": source])
    }

    /// step: tapped, bought, failed, restored, notFound · product: noads, needles10/30/80.
    static func purchase(_ step: String, product: String) {
        Analytics.signal("purchase", ["step": step, "product": product])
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

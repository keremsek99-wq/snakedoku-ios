import Foundation

/// Anonymous aggregate counts (1.5.2), sent to our own worker (funnel-worker/ in this repo,
/// deployed as purl-funnel) instead of an analytics company.
///
/// A count is an event name, a level or a short detail, and a coarse context: app version,
/// region, language, App Store / TestFlight / debug, and the UTC day. No user or device id,
/// no advertising id, nothing typed. The allow-list is funnel-worker/events.json.
/// Off when no endpoint is configured, in CI screenshot runs and under unit tests;
/// Debug builds send only with the `purl.funnel.debug` default set, and are marked env=debug.
@MainActor
enum Analytics {
    private(set) static var isOn = false
    private static var sender: FunnelSender?
    /// Tests watch what would be counted, even with sending off.
    static var observer: ((FunnelEvent) -> Void)?

    static func start(hadProgress: Bool = false) {
        guard !isOn, !Ads.screenshotMode, !runningTests, sendingAllowed, let endpoint else { return }
        sender = FunnelSender(endpoint: endpoint)
        isOn = true
        sender?.noteOpen(context: context(), hadProgress: hadProgress)
    }

    /// Back in front: one open per UTC day, and leftovers go out.
    static func becameActive(hadProgress: Bool) {
        sender?.noteOpen(context: context(), hadProgress: hadProgress)
    }

    static func wentToBackground() {
        sender?.flush()
    }

    static func count(_ name: String, level: Int = 0, detail: String = "", n: Int = 1, once: String? = nil) {
        let event = FunnelEvent(name: name, level: level, detail: detail, n: n, onceKey: once)
        observer?(event)
        guard isOn else { return }
        sender?.add(event, context: context())
    }

    /// The endpoint from Info.plist (PurlFunnelEndpoint); nil when empty or not https. Clear it to stop sending.
    nonisolated static var endpoint: URL? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "PurlFunnelEndpoint") as? String else { return nil }
        let text = raw.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, !text.hasPrefix("$("), let url = URL(string: text), url.scheme == "https" else { return nil }
        return url
    }

    private static var sendingAllowed: Bool {
        #if DEBUG
        return UserDefaults.standard.bool(forKey: "purl.funnel.debug")
        #else
        return true
        #endif
    }

    private static var runningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    static func context(now: Date = Date()) -> FunnelContext {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        #if DEBUG
        let env = "debug"
        #else
        // TestFlight installs carry a sandbox receipt; App Store installs do not.
        let env = Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt" ? "testflight" : "appstore"
        #endif
        return FunnelContext(version: version, region: region(Locale.current.region?.identifier),
                             lang: language(Bundle.main.preferredLocalizations.first), env: env,
                             day: FunnelBook.utcDay(now))
    }

    /// Two capital letters, or ZZ.
    nonisolated static func region(_ code: String?) -> String {
        guard let code, code.count == 2, code.allSatisfy({ $0.isASCII && $0.isUppercase }) else { return "ZZ" }
        return code
    }

    /// The UI language's first subtag ("pt-BR" → "pt"), or "und".
    nonisolated static func language(_ code: String?) -> String {
        let first = (code ?? "").split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map { String($0).lowercased() } ?? ""
        guard (2...3).contains(first.count), first.allSatisfy({ $0.isASCII && $0.isLowercase }) else { return "und" }
        return first
    }
}

/// Every count the app makes, in one place, so the worker's allow-list and the reports stay
/// in step. How to read them: notes/analytics.md.
/// `level` is the level number; daily patches use 0 (or the "daily" group).
@MainActor
enum Track {
    private typealias B = FunnelBook

    private static func levelOrZero(_ level: Int?) -> Int {
        level.map(B.levelBucket) ?? 0
    }

    /// First time this install opens a level. kind: Puzzle.kindLabel.
    static func levelStarted(_ level: Int, tier: String, kind: String = "regular") {
        let bucket = B.levelBucket(level)
        Analytics.count("level_start", level: bucket, once: "level_start.\(bucket)")
    }

    /// seconds: start to last hole · needles: hints used · flawless: the gold stitch was earned ·
    /// helped: finished with a needle or a spool won back.
    static func levelCompleted(_ level: Int, seconds: Int, moves: Int, needles: Int, tangles: Int, flawless: Bool,
                               kind: String = "regular", helped: Bool = false) {
        let group = B.kindGroup(kind)
        let bucket = B.levelBucket(level)
        Analytics.count("level_done", level: bucket, once: "level_done.\(bucket)")
        Analytics.count("level_complete", detail: group)
        Analytics.count("solve_time", detail: "\(group):\(B.secondsBucket(seconds))")
        if helped || needles > 0 { Analytics.count("solve_helped", detail: group) }
        if flawless { Analytics.count("gold_stitch", detail: group) }
    }

    /// Purl has no game over: a fail is a tangle (a dead end that costs a spool).
    static func levelFail(level: Int?, spoolsLeft: Int, kind: String = "regular") {
        Analytics.count("tangle", detail: level == nil ? "daily" : B.kindGroup(kind))
    }

    static func levelRestart(level: Int?, holes: Int, kind: String = "regular") {
        Analytics.count("restart", detail: level == nil ? "daily" : B.kindGroup(kind))
    }

    static func hintUsed(level: Int?, needlesLeft: Int) {
        Analytics.count("hint_used", level: levelOrZero(level))
    }

    /// The yarn knocked into a thimble (1.4). Many knocks on a teach level = the lesson isn't landing.
    static func thimbleBump(level: Int?) {
        Analytics.count("thimble_bump", level: levelOrZero(level))
    }

    /// The last needle was just used.
    static func needleBalanceZero(level: Int?) {
        Analytics.count("needle_zero", level: levelOrZero(level))
    }

    /// holes < 0: Undo took back a drag or a hint; > 0: it brought back a cut or restarted line.
    static func undo(level: Int?, holes: Int) {
        guard level != nil else { return }
        Analytics.count("undo", detail: holes < 0 ? "back" : "forward")
    }

    /// A No Ads owner (or a first-session player) opened a needle box without an ad.
    static func freeNeedleBox(left: Int) {
        Analytics.count("needle_box", detail: "free")
    }

    /// A missed day stitched later from the album (1.3).
    static func dailyLate(seconds: Int, needles: Int) {
        Analytics.count("daily_complete", detail: "late")
    }

    static func dailyCompleted(seconds: Int, needles: Int, streak: Int) {
        Analytics.count("daily_complete", detail: "on_time")
        Analytics.count("daily_streak", detail: B.streakBucket(streak))
    }

    // MARK: 1.5 retention

    /// A first solve moved the gold thread: grew (with any needles it paid), held or snapped.
    static func goldThread(_ step: GoldThreadStep, level: Int) {
        if step.grew {
            Analytics.count("gold_thread", level: min(max(step.after, 1), 500), detail: "grew")
            if step.needles > 0 { Analytics.count("needles_earned", detail: "gold_thread", n: step.needles) }
        } else if step.held {
            Analytics.count("gold_thread", level: min(max(step.before, 1), 500), detail: "held")
        } else if step.snapped {
            Analytics.count("gold_thread", level: min(max(step.before, 1), 500), detail: "snapped")
        }
    }

    /// A hard or very hard patch's first solve: paid, or finished with help and paid nothing (1.5.1).
    static func bossReward(kind: LevelKind, paid: Int) {
        let name = kind == .veryhard ? "veryhard" : "hard"
        Analytics.count("boss_reward", detail: "\(name):\(paid > 0 ? "paid" : "helped")")
        if paid > 0 { Analytics.count("needles_earned", detail: name, n: paid) }
    }

    static func teyelEarned(_ count: Int, holding: Int) {
        Analytics.count("teyel", detail: "earned", n: max(1, count))
    }

    static func teyelUsed(_ count: Int, streak: Int) {
        Analytics.count("teyel", detail: "used", n: max(1, count))
    }

    /// The rewarded ad offered after a tangle that would cut the gold thread (1.5).
    static func spoolRestore(_ result: String, level: Int, thread: Int) {
        Analytics.count("spool_restore", detail: result == "restored" ? "restored" : "offered")
    }

    static func hardIntroShown(level: Int) {
        Analytics.count("hard_intro", once: "hard_intro")
    }

    static func chapterCompleted(_ chapter: Int) {
        let number = min(max(chapter, 1), 200)
        Analytics.count("chapter_done", level: number, once: "chapter_done.\(number)")
        Analytics.count("needles_earned", detail: "chapter", n: ProgressData.needlesPerChapter)
    }

    static func memoryViewed(chapter: Int, skipped: Bool) {
        Analytics.count("memory", level: min(max(chapter, 1), 200), detail: skipped ? "skipped" : "viewed")
    }

    /// reward: needles, spool · result: earned, free (ads off), closed, unavailable.
    static func rewardedAd(reward: String, result: String) {
        Analytics.count("ad_rewarded", detail: B.pair(reward, result))
        if reward == "needles" && (result == "earned" || result == "free") {
            Analytics.count("needle_box", detail: result == "free" ? "free" : "ad")
        }
    }

    /// After a patch card's Next, when the rules allow one. result: shown, unavailable.
    static func interstitial(level: Int, result: String) {
        Analytics.count("ad_interstitial", detail: result == "shown" ? "shown" : "unavailable")
    }

    /// offer: noads, needle_box, needle_offer · source: patch, settings, level, daily, ...
    static func offerShown(_ offer: String, source: String) {
        Analytics.count("offer_shown", detail: B.pair(offer, source))
    }

    /// step · product: noads, needles10/30/80.
    /// - tapped: the buy button (noads counted from 1.5.3; needle packs since 1.3)
    /// - unavailable: the product could not be loaded, so no purchase sheet opened (1.5.3)
    /// - bought, failed: the purchase sheet's result
    /// - restored, notFound, restore_failed: Restore purchase found No Ads / found nothing /
    ///   could not reach the App Store (restore_failed from 1.5.3). notFound is never
    ///   "product not found".
    static func purchase(_ step: String, product: String) {
        Analytics.count("purchase", detail: B.pair(step, product))
    }

    static func collectionOpened(tab: String, owned: Int) {
        Analytics.count("collection_open", detail: B.clean(tab))
    }

    static func collectionUnlocked(_ items: [String]) {
        for item in items {
            let id = B.clean(item)
            Analytics.count("collection_unlocked", detail: id, once: "collection_unlocked.\(id)")
        }
    }

    static func collectionEquipped(_ item: String) {
        Analytics.count("collection_equipped", detail: B.clean(item))
    }

    /// Apple's rating sheet was requested after a solve (`ReviewMoments`). iOS decides whether it
    /// actually appears, so this counts requests. Daily patch or level, nothing more.
    static func reviewPromptShown(level: Int?) {
        Analytics.count("review_prompt_shown", detail: level == nil ? "daily" : "level")
    }

    static func reminderAnswered(accepted: Bool) {
        Analytics.count("reminder", detail: accepted ? "yes" : "no")
    }

    static func reminderOpened(kind: String) {
        Analytics.count("reminder_opened", detail: B.clean(kind))
    }

    static func deepLink(_ target: String) {
        Analytics.count("deep_link", detail: B.clean(target.isEmpty ? "none" : target))
    }

    /// A pin found while playing (1.3).
    static func badgeEarned(_ id: String) {
        let badge = B.clean(id)
        Analytics.count("badge", detail: badge, once: "badge.\(badge)")
    }

    /// Pins an earlier version's progress already earned, found at launch.
    static func badgesBackfilled(_ count: Int) {
        Analytics.count("badge_backfill", n: max(1, count))
    }
}

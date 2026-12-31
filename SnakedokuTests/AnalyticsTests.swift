import XCTest
@testable import Snakedoku

/// Every count the app can make must fit the worker's allow-list (funnel-worker/events.json),
/// or the worker drops it in silence. This runs each Track call and checks what it would send.
@MainActor
final class AnalyticsTests: XCTestCase {
    private var seen: [FunnelEvent] = []

    override func setUp() async throws {
        seen = []
        Analytics.observer = { [weak self] event in self?.seen.append(event) }
    }

    override func tearDown() async throws {
        Analytics.observer = nil
    }

    /// Unit tests must never send, whatever endpoint the build carries.
    func testOffUnderUnitTests() {
        Analytics.start()
        XCTAssertFalse(Analytics.isOn)
        Track.levelStarted(1, tier: "intro")
        XCTAssertEqual(seen.map(\.name), ["level_start"])
    }

    func testEveryCountFitsTheWorkerList() throws {
        let catalog = try Catalog.load()

        Track.levelStarted(1, tier: "intro")
        Track.levelStarted(640, tier: "late", kind: "teach-thimble")
        Track.levelCompleted(12, seconds: 40, moves: 9, needles: 1, tangles: 0, flawless: false, helped: true)
        Track.levelCompleted(70, seconds: 400, moves: 30, needles: 0, tangles: 2, flawless: true, kind: "veryhard")
        Track.levelCompleted(1000, seconds: 5, moves: 3, needles: 0, tangles: 0, flawless: true, kind: "piece-ribbon")
        Track.levelFail(level: nil, spoolsLeft: 2)
        Track.levelFail(level: 50, spoolsLeft: 1, kind: "hard")
        Track.levelRestart(level: 3, holes: 7, kind: "breather")
        Track.hintUsed(level: 4, needlesLeft: 0)
        Track.hintUsed(level: nil, needlesLeft: 2)
        Track.thimbleBump(level: 49)
        Track.needleBalanceZero(level: 4)
        Track.undo(level: 4, holes: -3)
        Track.undo(level: 4, holes: 5)
        Track.freeNeedleBox(left: 2)
        Track.dailyLate(seconds: 90, needles: 0)
        Track.dailyCompleted(seconds: 90, needles: 0, streak: 1)
        Track.dailyCompleted(seconds: 90, needles: 0, streak: 45)
        Track.goldThread(GoldThreadStep(before: 4, after: 5, needles: 2), level: 30)
        Track.goldThread(GoldThreadStep(before: 4, after: 0, needles: 0), level: 31)
        Track.goldThread(GoldThreadStep(before: 4, after: 4, needles: 0, held: true), level: 32)
        Track.bossReward(kind: .hard, paid: 1)
        Track.bossReward(kind: .veryhard, paid: 0)
        Track.teyelEarned(1, holding: 1)
        Track.teyelUsed(2, streak: 6)
        Track.spoolRestore("offered", level: 31, thread: 4)
        Track.spoolRestore("restored", level: 31, thread: 4)
        Track.hardIntroShown(level: 50)
        Track.chapterCompleted(3)
        Track.memoryViewed(chapter: 3, skipped: true)
        Track.rewardedAd(reward: "needles", result: "earned")
        Track.rewardedAd(reward: "spool", result: "free")
        Track.rewardedAd(reward: "needles", result: "unavailable")
        Track.interstitial(level: 12, result: "shown")
        Track.interstitial(level: 12, result: "unavailable")
        Track.offerShown("noads", source: "patch")
        Track.offerShown("needle_box", source: "daily")
        Track.offerShown("needle_offer", source: "first_zero")
        Track.offerShown("noads", source: "settings")
        Track.purchase("tapped", product: "needles10")
        Track.purchase("tapped", product: "noads")
        Track.purchase("unavailable", product: "noads")
        Track.purchase("unavailable", product: "needles80")
        Track.purchase("failed", product: "noads")
        Track.purchase("bought", product: "noads")
        Track.purchase("restored", product: "noads")
        Track.purchase("notFound", product: "noads")
        Track.purchase("restore_failed", product: "noads")
        Track.collectionOpened(tab: "threads", owned: 4)
        Track.collectionUnlocked(["needle.brass", "thread.sage"])
        Track.collectionEquipped("kitten.bow")
        Track.reminderAnswered(accepted: true)
        Track.reminderOpened(kind: "daily")
        Track.reviewPromptShown(level: 12)
        Track.reviewPromptShown(level: nil)
        Track.deepLink("sewing-box")
        Track.deepLink("")
        Track.badgeEarned("first-patch")
        Track.badgesBackfilled(3)

        XCTAssertGreaterThan(seen.count, 50)
        for event in seen {
            XCTAssertNil(catalog.problem(with: event), "\(event)")
        }
    }

    func testOncePerInstallCountsCarryAKey() {
        Track.levelCompleted(12, seconds: 40, moves: 9, needles: 0, tangles: 0, flawless: true)
        Track.badgeEarned("first-patch")
        Track.chapterCompleted(2)
        XCTAssertEqual(seen.first { $0.name == "level_done" }?.onceKey, "level_done.12")
        XCTAssertEqual(seen.first { $0.name == "badge" }?.onceKey, "badge.first-patch")
        XCTAssertEqual(seen.first { $0.name == "chapter_done" }?.onceKey, "chapter_done.2")
        XCTAssertNil(seen.first { $0.name == "level_complete" }?.onceKey)
    }

    func testHelpAndGoldAreCountedApart() {
        Track.levelCompleted(12, seconds: 40, moves: 9, needles: 1, tangles: 0, flawless: false, helped: true)
        XCTAssertEqual(seen.map(\.name), ["level_done", "level_complete", "solve_time", "solve_helped"])
        seen = []
        Track.levelCompleted(13, seconds: 40, moves: 9, needles: 0, tangles: 0, flawless: true)
        XCTAssertEqual(seen.map(\.name), ["level_done", "level_complete", "solve_time", "gold_stitch"])
    }

    func testNeedlesEarnedNameTheirSource() {
        Track.goldThread(GoldThreadStep(before: 4, after: 5, needles: 2), level: 30)
        Track.bossReward(kind: .hard, paid: 1)
        Track.chapterCompleted(3)
        let earned = seen.filter { $0.name == "needles_earned" }
        XCTAssertEqual(earned.map(\.detail), ["gold_thread", "hard", "chapter"])
        XCTAssertEqual(earned.map(\.n), [2, 1, ProgressData.needlesPerChapter])
    }
}

/// funnel-worker/events.json, read the way the worker reads it.
private struct Catalog {
    let patterns: [String: NSRegularExpression]
    let events: [String: [String: Any]]

    static func load() throws -> Catalog {
        let bundle = Bundle(for: AnalyticsTests.self)
        let url = try XCTUnwrap(bundle.url(forResource: "events", withExtension: "json"), "events.json is not in the test bundle")
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let rawPatterns = try XCTUnwrap(root["patterns"] as? [String: String])
        let apps = try XCTUnwrap(root["apps"] as? [String: Any])
        let purl = try XCTUnwrap(apps["purl"] as? [String: [String: Any]])
        var patterns: [String: NSRegularExpression] = [:]
        for (key, source) in rawPatterns { patterns[key] = try NSRegularExpression(pattern: source) }
        return Catalog(patterns: patterns, events: purl)
    }

    func problem(with event: FunnelEvent) -> String? {
        guard let rule = events[event.name] else { return "unknown name" }
        if let range = rule["level"] as? [Int], range.count == 2 {
            if event.level < range[0] || event.level > range[1] { return "level out of range" }
        } else if event.level != 0 {
            return "level must be 0"
        }
        switch rule["detail"] {
        case nil:
            if !event.detail.isEmpty { return "detail must be empty" }
        case let list as [String]:
            if !list.contains(event.detail) { return "detail not in list" }
        case let name as String:
            guard let pattern = patterns[name] else { return "missing pattern \(name)" }
            let range = NSRange(event.detail.startIndex..., in: event.detail)
            if pattern.firstMatch(in: event.detail, range: range) == nil { return "detail does not match \(name)" }
        default:
            return "bad rule"
        }
        if event.n < 1 || event.n > 1000 { return "n out of range" }
        return nil
    }
}

import XCTest
@testable import Snakedoku

/// Nine's pincushion (1.3): 26 pins, 12 secret, mirrored to Game Center.
final class BadgeTests: XCTestCase {
    private let utc = PackStore.dailyCalendar

    private func utcDate(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        utc.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    private func calendar(_ zone: String) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: zone)!
        return c
    }

    func testCatalogue() {
        XCTAssertEqual(Badges.all.count, 26)
        XCTAssertEqual(Badges.secretCount, 12)
        XCTAssertEqual(Set(Badges.all.map(\.id)).count, 26)
        let points = Badges.all.map(\.points)
        XCTAssertTrue(points.allSatisfy { (1...100).contains($0) })
        XCTAssertLessThanOrEqual(points.reduce(0, +), 1000, "Game Center allows 1,000 points per game")
        for badge in Badges.all {
            XCTAssertTrue(badge.gameCenterID.hasPrefix("com.keremsekerci.snakedoku.badge."))
            XCTAssertLessThanOrEqual(badge.gameCenterID.count, 100)
            // Events only for moments; every secret pin has a riddle.
            XCTAssertEqual(badge.isSecret, badge.hint != nil)
        }
        // The pin glyph parser has no arcs.
        for badge in Badges.all {
            for d in [badge.glyph.fill, badge.glyph.stroke].compactMap({ $0 }) {
                XCTAssertNil(d.rangeOfCharacter(from: CharacterSet(charactersIn: "aA")), badge.id)
            }
        }
        XCTAssertGreaterThanOrEqual(PackStore.shared.levels.count, 1000, "levels_1000 needs at least 1,000 levels")
    }

    func testOldSaveFilesLoadWithEmptyPincushion() throws {
        let raw = #"{"level": 5, "levelsSolved": 4, "hintsUsed": 0, "daily": {}, "needles": 3, "seenPrologue": true}"#
        let data = try JSONDecoder().decode(ProgressData.self, from: Data(raw.utf8))
        XCTAssertTrue(data.badges.isEmpty)
        XCTAssertEqual(data.kittenPets, 0)
        XCTAssertEqual(data.weekLevels, 0)
    }

    /// Players coming from 1.2 get the pins their progress already earned, quietly.
    func testBackfillIsQuietAndUnseen() {
        var seed = ProgressData()
        seed.level = 64
        seed.flawless = [50]
        let store = ProgressStore(fileURL: nil, seed: seed)
        XCTAssertTrue(store.hasBadge("first_knot"))
        XCTAssertTrue(store.hasBadge("first_quilt"))
        XCTAssertTrue(store.hasBadge("first_gold"))
        XCTAssertFalse(store.hasBadge("three_quilts"))
        XCTAssertTrue(store.newBadges.isEmpty, "no notes at launch")
        XCTAssertEqual(Set(store.unseenBadges.map(\.id)), ["first_knot", "first_quilt", "first_gold"])
        store.markBadgesSeen()
        XCTAssertTrue(store.unseenBadges.isEmpty)
    }

    func testPlayingAnnouncesNewPins() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        store.recordLevel(1, hints: 0)
        XCTAssertEqual(store.newBadges.map(\.id), ["first_knot"])
    }

    func testAwardOnlyMomentsAndOnlyOnce() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        XCTAssertFalse(store.award("first_knot"), "totals are not awarded by hand")
        XCTAssertFalse(store.award("nope"))
        XCTAssertTrue(store.award(Badges.nightOwl))
        XCTAssertFalse(store.award(Badges.nightOwl))
        XCTAssertEqual(store.newBadges.map(\.id), [Badges.nightOwl])
    }

    func testMoments() {
        let istanbul = calendar("Europe/Istanbul")
        // 00:30 UTC is 03:30 in Istanbul: a night owl there, and the daily's first five minutes have passed.
        let night = utcDate(2026, 12, 12, 0, 30)
        var ids = Badges.moments(rows: 6, cols: 6, seconds: 90, needles: 1, firstTime: true, tangledAtLastHole: false,
                                 dailyKey: nil, now: night, localCalendar: istanbul)
        XCTAssertEqual(ids, [Badges.nightOwl])
        ids = Badges.moments(rows: 6, cols: 6, seconds: 90, needles: 1, firstTime: true, tangledAtLastHole: false,
                             dailyKey: nil, now: utcDate(2026, 12, 12, 9), localCalendar: istanbul)
        XCTAssertTrue(ids.isEmpty)

        let noon = utcDate(2026, 12, 12, 12)
        func at(_ rows: Int, _ seconds: Int, _ needles: Int, first: Bool = true) -> [String] {
            Badges.moments(rows: rows, cols: rows, seconds: seconds, needles: needles, firstTime: first,
                           tangledAtLastHole: false, dailyKey: nil, now: noon, localCalendar: utc)
        }
        XCTAssertEqual(at(7, 15, 0), [Badges.lightning])
        XCTAssertEqual(at(8, 12, 0), [Badges.lightning])
        XCTAssertEqual(at(7, 16, 0), [])
        XCTAssertEqual(at(6, 10, 0), [], "small boards don't count")
        XCTAssertEqual(at(7, 12, 1), [], "no needle")
        XCTAssertEqual(at(7, 12, 0, first: false), [], "a replayed board doesn't count")
        XCTAssertEqual(at(7, 600, 0), [Badges.patience])
        XCTAssertEqual(at(7, 700, 2), [])
        XCTAssertEqual(Badges.moments(rows: 6, cols: 6, seconds: 40, needles: 0, firstTime: true, tangledAtLastHole: true,
                                      dailyKey: nil, now: noon, localCalendar: utc), [Badges.lastHole])
    }

    func testDailyEdges() {
        let key = PackStore.dayKey(utcDate(2026, 12, 12), calendar: utc)
        func daily(_ h: Int, _ m: Int, key k: String = key) -> [String] {
            Badges.moments(rows: 6, cols: 6, seconds: 80, needles: 0, firstTime: true, tangledAtLastHole: false,
                           dailyKey: k, now: utcDate(2026, 12, 12, h, m), localCalendar: utc)
        }
        XCTAssertEqual(daily(0, 3), [Badges.earlyBird])
        XCTAssertEqual(daily(23, 56), [Badges.lastMinute])
        XCTAssertEqual(daily(12, 0), [])
        // Yesterday's daily finished just after midnight is not early for today's.
        let yesterday = PackStore.dayKey(utcDate(2026, 12, 11), calendar: utc)
        XCTAssertEqual(daily(0, 3, key: yesterday), [])
    }

    func testGoldQuiltNeedsAWholeChapter() {
        var data = ProgressData()
        data.flawless = Set(25...47)
        XCTAssertFalse(Badges.stats(from: data).goldQuilt)
        data.flawless.insert(48)
        XCTAssertTrue(Badges.stats(from: data).goldQuilt)
    }

    func testQuickDailyIgnoresNeedlesAndLateDays() {
        var data = ProgressData()
        data.daily["2026-12-01"] = DailyResult(seconds: 50, hints: 1)
        data.daily["2026-12-02"] = DailyResult(seconds: 40, hints: 0, late: true)
        XCTAssertFalse(Badges.stats(from: data).quickDaily)
        XCTAssertEqual(Badges.stats(from: data).lateDays, 1)
        data.daily["2026-12-03"] = DailyResult(seconds: 59, hints: 0)
        XCTAssertTrue(Badges.stats(from: data).quickDaily)
    }

    func testKittenAndTunes() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        for _ in 1..<Badges.kittenPetsNeeded { store.petKitten() }
        XCTAssertFalse(store.hasBadge("cat_nap"))
        store.petKitten()
        XCTAssertTrue(store.hasBadge("cat_nap"))
        for _ in 0..<Badges.tunePlaysNeeded { store.countTunePlay() }
        XCTAssertTrue(store.hasBadge("by_ear"))
    }

    func testSundayBestNeedsEarnedPieces() {
        var seed = ProgressData()
        seed.level = 300
        seed.noNeedleSolves = 10
        let store = ProgressStore(fileURL: nil, seed: seed)
        XCTAssertFalse(store.hasBadge("sunday_best"))
        store.equip(SewingBox.find("needle.brass"), in: .needle)
        store.equip(SewingBox.find("buttons.wood"), in: .buttons)
        XCTAssertFalse(store.hasBadge("sunday_best"))
        store.equip(SewingBox.find("kitten.scarf"), in: .kitten)
        XCTAssertTrue(store.hasBadge("sunday_best"))
    }

    /// Every secret pin gives Düğüm the detective cap, outside the box's 28 pieces.
    func testSecretsEarnTheDetectiveCap() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        let cap = SewingBox.detectiveCap
        XCTAssertFalse(store.owns(cap))
        for badge in Badges.secrets where badge.rule == .event { store.award(badge.id) }
        XCTAssertFalse(store.owns(cap), "four secrets come from totals")
        var data = store.data
        data.daily["2026-12-01"] = DailyResult(seconds: 70, hints: 0, late: true)
        data.kittenPets = Badges.kittenPetsNeeded
        data.tunePlays = Badges.tunePlaysNeeded
        data.level = 300
        data.noNeedleSolves = 10
        data.sewing.formUnion(["needle.brass", "buttons.wood", "kitten.scarf"])
        data.equipped = ["needle": "needle.brass", "buttons": "buttons.wood", "kitten": "kitten.scarf"]
        let full = ProgressStore(fileURL: nil, seed: data)
        XCTAssertEqual(Badges.secretsFound(in: full.data.badges), 12)
        XCTAssertTrue(full.owns(cap))
        XCTAssertEqual(SewingBox.all.count, 28, "the box's count and Nine's signature don't move")
        XCTAssertFalse(SewingBox.items(in: .kitten).contains(cap))
        XCTAssertTrue(SewingBox.shown(in: .kitten).contains(cap))
        XCTAssertFalse(SewingBox.completeSlots(owned: [cap.id]).contains(.kitten))
    }

    func testCapIsAnnouncedWhenTheLastSecretIsFound() {
        var data = ProgressData()
        data.badges = Set(Badges.secrets.map(\.id)).subtracting([Badges.showOff])
        let store = ProgressStore(fileURL: nil, seed: data)
        XCTAssertFalse(store.owns(SewingBox.detectiveCap))
        store.award(Badges.showOff)
        XCTAssertTrue(store.owns(SewingBox.detectiveCap))
        XCTAssertEqual(store.newSewing.items.map(\.id), [SewingBox.detectiveCap.id])
    }

    func testGameCenterPercent() {
        let stats = BadgeStats(levelsDone: 50)
        let hundred = Badges.find("levels_100")!
        XCTAssertEqual(Badges.percent(hundred, owned: false, stats: stats), 50, accuracy: 0.01)
        XCTAssertEqual(Badges.percent(hundred, owned: true, stats: stats), 100)
        let secret = Badges.find("cat_nap")!
        XCTAssertEqual(Badges.percent(secret, owned: false, stats: BadgeStats(kittenPets: 5)), 0, "secrets stay hidden")
    }

    func testWeeksStartMondayUTC() {
        // 14.12.2026 is a Monday.
        XCTAssertEqual(ProgressStore.weekKey(for: utcDate(2026, 12, 14, 0, 1)), "2026-12-14")
        XCTAssertEqual(ProgressStore.weekKey(for: utcDate(2026, 12, 20, 23, 59)), "2026-12-14")
        XCTAssertEqual(ProgressStore.weekKey(for: utcDate(2026, 12, 13, 23, 59)), "2026-12-07")
    }

    func testWeeklyCountCountsFirstSolvesThisWeek() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        store.recordLevel(1, hints: 0)
        store.recordLevel(2, hints: 0)
        store.recordLevel(1, hints: 0)
        XCTAssertEqual(store.weekLevels(), 2, "replays don't count")
        XCTAssertEqual(store.weekLevels(now: Date().addingTimeInterval(8 * 86_400)), 0, "a new week starts at zero")
    }
}

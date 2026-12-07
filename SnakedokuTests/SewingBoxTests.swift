import XCTest
@testable import Snakedoku

final class SewingBoxTests: XCTestCase {
    private let cal = PackStore.dailyCalendar

    private func key(_ y: Int, _ m: Int, _ d: Int) -> String {
        PackStore.dayKey(cal.date(from: DateComponents(year: y, month: m, day: d))!, calendar: cal)
    }

    private func days(_ y: Int, _ m: Int, _ range: ClosedRange<Int>) -> [String: DailyResult] {
        Dictionary(uniqueKeysWithValues: range.map { (key(y, m, $0), DailyResult(seconds: 60, hints: 0)) })
    }

    func testCatalogue() {
        XCTAssertEqual(SewingBox.all.count, 28)
        XCTAssertEqual(Set(SewingBox.all.map(\.id)).count, 28)
        XCTAssertEqual(SewingBox.items(in: .needle).count, 7)
        XCTAssertEqual(SewingBox.items(in: .buttons).count, 11)
        XCTAssertEqual(SewingBox.items(in: .thimble).count, 5)
        XCTAssertEqual(SewingBox.items(in: .kitten).count, 5)
        XCTAssertEqual(SewingBox.all.filter { $0.rule == .start }.count, 2)
        for n in 1...10 {
            XCTAssertTrue(SewingBox.items(in: .buttons).contains { $0.rule == .chapter(n) }, "chapter \(n) buttons")
        }
    }

    func testFreshPlayerOwnsOnlyTheStarters() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        XCTAssertEqual(store.data.sewing, ["needle.steel", "buttons.mustard"])
        XCTAssertTrue(store.unseenSewing.isEmpty)
        XCTAssertEqual(store.equipped(.needle)?.id, "needle.steel")
        XCTAssertEqual(store.equipped(.buttons)?.id, "buttons.mustard")
        XCTAssertNil(store.equipped(.kitten))
        XCTAssertTrue(store.newSewing.isEmpty)
    }

    /// A 1.0 player with three chapters and a week of dailies gets them on the first 1.2 launch.
    func testBackfillFromOldProgress() {
        var seed = ProgressData()
        seed.level = 73
        seed.daily = days(2026, 12, 1...7)
        let store = ProgressStore(fileURL: nil, seed: seed)
        let owned = store.data.sewing
        for id in ["buttons.wood", "buttons.shell", "buttons.buoy", "needle.net",
                   "thimble.cotton", "thimble.copper", "needle.redbead"] {
            XCTAssertTrue(owned.contains(id), id)
        }
        XCTAssertFalse(owned.contains("buttons.snow"))
        XCTAssertFalse(owned.contains("kitten.ribbon"))   // tangles were not counted before 1.2
        XCTAssertEqual(store.unseenSewing.count, 7)
        XCTAssertTrue(store.newSewing.isEmpty)            // one note in the box, no card per item
        XCTAssertEqual(store.waitingInBox.items.count, 7) // the home screen note
        store.markSewingSeen()
        XCTAssertTrue(store.unseenSewing.isEmpty)
        XCTAssertTrue(store.waitingInBox.isEmpty)
    }

    func testFreshPlayerGetsNoWaitingNote() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        XCTAssertTrue(store.waitingInBox.isEmpty)
        XCTAssertFalse(store.sewingComplete)
    }

    func testSignatureNeedsEveryPiece() {
        var seed = ProgressData()
        seed.sewing = Set(SewingBox.all.map(\.id))
        let store = ProgressStore(fileURL: nil, seed: seed)
        XCTAssertTrue(store.sewingComplete)
        seed.sewing.remove("kitten.crown")
        XCTAssertFalse(ProgressStore(fileURL: nil, seed: seed).sewingComplete)
    }

    func testNoNeedleSolvesCountFirstTimeOnly() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        for level in 1...9 { store.recordLevel(level, hints: 0) }
        store.recordLevel(10, hints: 1)
        store.recordLevel(3, hints: 0)        // replay: not counted
        XCTAssertEqual(store.data.noNeedleSolves, 9)
        XCTAssertFalse(store.data.sewing.contains("needle.brass"))
        store.recordLevel(11, hints: 0)
        XCTAssertTrue(store.data.sewing.contains("needle.brass"))
        XCTAssertEqual(store.newSewing.items.map(\.id), ["needle.brass"])
    }

    func testFirstTangleEarnsTheRibbon() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        store.recordTangle()
        XCTAssertEqual(store.newSewing.items.map(\.id), ["kitten.ribbon"])
        store.recordTangle()
        XCTAssertEqual(store.newSewing.items.count, 1)
    }

    func testSetBonusIsPaidOnce() {
        var seed = ProgressData()
        seed.daily = days(2027, 2, 1...28)   // a full February: every thimble
        let store = ProgressStore(fileURL: nil, seed: seed)
        XCTAssertTrue(SewingBox.items(in: .thimble).allSatisfy { store.owns($0) })
        XCTAssertEqual(store.data.needles, ProgressData.startingNeedles + SewingBox.needlesPerSet)
        store.refreshSewing()
        XCTAssertEqual(store.data.needles, ProgressData.startingNeedles + SewingBox.needlesPerSet)
        XCTAssertEqual(store.data.sewingBonus, ["thimble"])
    }

    func testStreakAndMonthStats() {
        var data = ProgressData()
        data.daily = days(2026, 11, 1...5).merging(days(2026, 11, 8...20)) { a, _ in a }
        let s = SewingBox.stats(from: data)
        XCTAssertEqual(s.dailyCount, 18)
        XCTAssertEqual(s.bestStreak, 13)
        XCTAssertEqual(s.bestMonth, 18)
        XCTAssertFalse(s.fullMonth)
        data.daily = days(2026, 11, 1...30)
        XCTAssertTrue(SewingBox.stats(from: data).fullMonth)
    }

    func testStreakCrossesMonths() {
        var data = ProgressData()
        data.daily = days(2026, 11, 28...30).merging(days(2026, 12, 1...4)) { a, _ in a }
        XCTAssertEqual(SewingBox.stats(from: data).bestStreak, 7)
    }

    func testEquipNeedsOwnership() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        store.equip(SewingBox.find("needle.brass"), in: .needle)
        XCTAssertEqual(store.equipped(.needle)?.id, "needle.steel")
        store.recordTangle()
        let ribbon = SewingBox.find("kitten.ribbon")!
        store.equip(ribbon, in: .kitten)
        XCTAssertEqual(store.equipped(.kitten), ribbon)
        store.equip(ribbon, in: .needle)               // wrong slot: ignored
        XCTAssertEqual(store.equipped(.needle)?.id, "needle.steel")
        store.equip(nil, in: .kitten)
        XCTAssertNil(store.equipped(.kitten))
        store.equip(SewingBox.find("thimble.cotton"), in: .thimble)   // shelf, not worn
        XCTAssertNil(store.data.equipped["thimble"])
    }

    func testOldSaveFilesStillLoad() throws {
        let old = #"{"level":30,"levelsSolved":31,"hintsUsed":2,"daily":{},"needles":4,"seenPrologue":true,"yarn":"sage"}"#
        let data = try JSONDecoder().decode(ProgressData.self, from: Data(old.utf8))
        XCTAssertEqual(data.level, 30)
        XCTAssertTrue(data.sewing.isEmpty)
        XCTAssertEqual(data.noNeedleSolves, 0)
        XCTAssertEqual(data.equipped, [:])
    }

    func testRoundTripKeepsTheBox() throws {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        store.recordTangle()
        store.equip(SewingBox.find("kitten.ribbon"), in: .kitten)
        let decoded = try JSONDecoder().decode(ProgressData.self, from: JSONEncoder().encode(store.data))
        XCTAssertEqual(decoded, store.data)
    }
}

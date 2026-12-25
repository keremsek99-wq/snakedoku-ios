import XCTest
@testable import Snakedoku

final class FunnelTests: XCTestCase {
    private let day1 = FunnelContext(version: "1.5.2", region: "TR", lang: "tr", env: "appstore", day: "2026-12-25")

    private func on(_ day: String) -> FunnelContext {
        var context = day1
        context.day = day
        return context
    }

    func testTheSameCountAddsUpInOneBucket() {
        var book = FunnelBook()
        book.add(FunnelEvent(name: "hint_used", level: 4), context: day1)
        book.add(FunnelEvent(name: "hint_used", level: 4), context: day1)
        book.add(FunnelEvent(name: "hint_used", level: 5), context: day1)
        XCTAssertEqual(book.pendingKeys, 2)
        XCTAssertEqual(book.nextBatch().first { $0.key.level == 4 }?.n, 2)
    }

    func testOncePerInstallIsOnce() {
        var book = FunnelBook()
        XCTAssertTrue(book.add(FunnelEvent(name: "level_done", level: 1, onceKey: "level_done.1"), context: day1))
        XCTAssertFalse(book.add(FunnelEvent(name: "level_done", level: 1, onceKey: "level_done.1"), context: on("2026-12-26")))
        XCTAssertEqual(book.pendingKeys, 1)
    }

    func testANewInstallCountsAFirstLaunchAndOneOpenADay() {
        var book = FunnelBook()
        book.noteOpen(context: day1, hadProgress: false)
        book.noteOpen(context: day1, hadProgress: false)
        book.noteOpen(context: on("2026-12-26"), hadProgress: true)
        book.noteOpen(context: on("2027-01-01"), hadProgress: true)
        book.noteOpen(context: on("2027-01-24"), hadProgress: true)
        let names = book.nextBatch().map { "\($0.key.name):\($0.key.detail):\($0.n)" }
        XCTAssertEqual(names, ["app_open:d0:1", "first_launch::1", "app_open:d1:1", "app_open:d7:1", "app_open:d30:1"])
        XCTAssertEqual(book.state.installDay, "2026-12-25")
    }

    func testAPlayerFromBefore152IsNotAFirstLaunch() {
        var book = FunnelBook()
        book.noteOpen(context: day1, hadProgress: true)
        let batch = book.nextBatch()
        XCTAssertEqual(batch.map(\.key.name), ["app_open"])
        XCTAssertEqual(batch.first?.key.detail, "upgrade")
        XCTAssertEqual(book.state.installDay, FunnelBook.unknownInstall)
    }

    func testBatchesAreTwentyOldestDayFirstAndSettleOnlyWhatWasSent() {
        var book = FunnelBook()
        for level in 1...25 { book.add(FunnelEvent(name: "hint_used", level: level), context: on("2026-12-26")) }
        book.add(FunnelEvent(name: "first_launch"), context: day1)
        let batch = book.nextBatch()
        XCTAssertEqual(batch.count, FunnelBook.batchSize)
        XCTAssertEqual(batch.first?.key.day, "2026-12-25")
        // A count added while the batch was out stays after it is settled.
        book.add(FunnelEvent(name: "first_launch"), context: day1)
        book.settle(batch)
        XCTAssertEqual(book.pendingKeys, 7)
        XCTAssertEqual(book.nextBatch().first { $0.key.name == "first_launch" }?.n, 1)
    }

    func testOfflineQueueKeepsTheNewestDays() {
        var book = FunnelBook()
        for level in 1...(FunnelBook.maxKeys + 10) {
            book.add(FunnelEvent(name: "hint_used", level: level), context: level <= 10 ? day1 : on("2026-12-26"))
        }
        XCTAssertEqual(book.pendingKeys, FunnelBook.maxKeys)
        XCTAssertFalse(book.nextBatch().contains { $0.key.day == "2026-12-25" })
    }

    func testTheStateSurvivesARoundTrip() throws {
        var book = FunnelBook()
        book.noteOpen(context: day1, hadProgress: false)
        book.add(FunnelEvent(name: "badge", detail: "first-patch", onceKey: "badge.first-patch"), context: day1)
        let data = try JSONEncoder().encode(book.state)
        XCTAssertEqual(try JSONDecoder().decode(FunnelState.self, from: data), book.state)
    }

    func testTheBodyCarriesOnlyTheListedFields() throws {
        var book = FunnelBook()
        book.add(FunnelEvent(name: "level_done", level: 12), context: day1)
        book.add(FunnelEvent(name: "first_launch"), context: day1)
        let data = try XCTUnwrap(FunnelBook.body(app: "purl", batch: book.nextBatch()))
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(root.keys), ["app", "events"])
        let events = try XCTUnwrap(root["events"] as? [[String: Any]])
        let allowed: Set<String> = ["name", "version", "region", "lang", "env", "day", "level", "detail", "n"]
        for event in events { XCTAssertTrue(Set(event.keys).isSubset(of: allowed), "\(event.keys)") }
        XCTAssertNil(events.first { ($0["name"] as? String) == "first_launch" }?["level"])
        XCTAssertEqual(events.first { ($0["name"] as? String) == "level_done" }?["level"] as? Int, 12)
    }

    func testBuckets() {
        XCTAssertEqual(FunnelBook.levelBucket(0), 1)
        XCTAssertEqual(FunnelBook.levelBucket(200), 200)
        XCTAssertEqual(FunnelBook.levelBucket(257), 250)
        XCTAssertEqual(FunnelBook.levelBucket(5000), 2000)
        XCTAssertEqual(FunnelBook.secondsBucket(29), "lt30")
        XCTAssertEqual(FunnelBook.secondsBucket(120), "120-300")
        XCTAssertEqual(FunnelBook.secondsBucket(301), "300plus")
        XCTAssertEqual(FunnelBook.sinceInstall(-1), "d0")
        XCTAssertEqual(FunnelBook.sinceInstall(10), "d8-13")
        XCTAssertEqual(FunnelBook.sinceInstall(31), "d31plus")
        XCTAssertEqual(FunnelBook.streakBucket(5), "4-6")
        XCTAssertEqual(FunnelBook.kindGroup("teach-thimble"), "teach")
        XCTAssertEqual(FunnelBook.kindGroup("piece-ribbon"), "piece")
        XCTAssertEqual(FunnelBook.kindGroup("anything"), "regular")
    }

    func testDetailsAreCleaned() {
        XCTAssertEqual(FunnelBook.pair("notFound", "noads"), "notfound:noads")
        XCTAssertEqual(FunnelBook.pair("tapped", "needles.30"), "tapped:needles.30")
        XCTAssertEqual(FunnelBook.pair("a-b", "c-d"), "a_b:c_d")
        XCTAssertEqual(FunnelBook.clean("Needle.Brass"), "needle.brass")
        XCTAssertEqual(FunnelBook.clean("3f2504e0"), "x3f2504e0")
        XCTAssertEqual(FunnelBook.clean(String(repeating: "a", count: 40)).count, 24)
    }

    @MainActor
    func testRegionAndLanguageAreCoarse() {
        XCTAssertEqual(Analytics.region("TR"), "TR")
        XCTAssertEqual(Analytics.region("419"), "ZZ")
        XCTAssertEqual(Analytics.region(nil), "ZZ")
        XCTAssertEqual(Analytics.language("pt-BR"), "pt")
        XCTAssertEqual(Analytics.language("zh_Hans"), "zh")
        XCTAssertEqual(Analytics.language("Base"), "und")
        XCTAssertEqual(Analytics.language(nil), "und")
        XCTAssertEqual(FunnelBook.days(from: "2026-12-31", to: "2027-01-01"), 1)
    }
}

import XCTest
@testable import Snakedoku

final class ChapterTests: XCTestCase {
    func testLevelsMapToChapters() {
        XCTAssertEqual(Chapter(level: 1).number, 1)
        XCTAssertEqual(Chapter(level: 24).number, 1)
        XCTAssertEqual(Chapter(level: 25).number, 2)
        XCTAssertEqual(Chapter(level: 64).number, 3)
        XCTAssertEqual(Chapter.slot(of: 64), 15)
        XCTAssertTrue(Chapter.isLastPatch(24))
        XCTAssertFalse(Chapter.isLastPatch(25))
        XCTAssertEqual(Chapter(number: 3).levels, 49...72)
    }

    func testTitles() {
        XCTAssertEqual(Chapter(number: 1).title, "Nine's kitchen")
        XCTAssertEqual(Chapter(number: 10).title, "Coming home")
        XCTAssertEqual(Chapter(number: 11).title, "Winter quilt 1")
        XCTAssertEqual(Chapter(number: 15).title, "Winter quilt 2")
        XCTAssertEqual(Chapter(number: 1).palette.count, 6)
    }
}

final class PatchDesignTests: XCTestCase {
    private let store = PackStore(bundle: .main)

    func testStableHash() {
        XCTAssertEqual(PatchDesign.stableHash("L-1"), 2_725_752_107_901_890_649)
    }

    func testRunsFollowTheButtons() {
        for n in 1...200 {
            guard let puzzle = store.level(n) else { return XCTFail("level \(n)") }
            let design = PatchDesign(puzzle: puzzle, palette: Chapter(level: n).palette)
            XCTAssertEqual(design.runCount, puzzle.lastNumber - 1, puzzle.id)
            var previous = 0
            for cell in puzzle.solution {
                let run = design.run[cell]
                XCTAssertTrue(run == previous || run == previous + 1, puzzle.id)
                previous = run
            }
            for i in 1..<design.runCount {
                XCTAssertNotEqual(design.colorSlots[i], design.colorSlots[i - 1], puzzle.id)
                XCTAssertNotEqual(design.motifs[i], design.motifs[i - 1], puzzle.id)
            }
        }
    }

    func testSamePuzzleSamePatch() {
        guard let puzzle = store.level(64) else { return XCTFail("level 64") }
        let a = PatchDesign(puzzle: puzzle, palette: Chapter(level: 64).palette)
        let b = PatchDesign(puzzle: puzzle, palette: Chapter(level: 64).palette)
        XCTAssertEqual(a.colorSlots, b.colorSlots)
        XCTAssertEqual(a.motifs, b.motifs)
        XCTAssertEqual(a.run, b.run)
    }

    func testMelodyHasOneNotePerButtonAndResolves() {
        for n in 1...200 {
            guard let puzzle = store.level(n) else { return XCTFail("level \(n)") }
            let notes = PatchDesign.melody(for: puzzle)
            XCTAssertEqual(notes.count, puzzle.lastNumber, puzzle.id)
            XCTAssertEqual(notes.last, 72, puzzle.id)
            XCTAssertTrue(notes.allSatisfy { PatchDesign.scale.contains($0) }, puzzle.id)
        }
        guard let first = store.level(1) else { return XCTFail("level 1") }
        XCTAssertEqual(PatchDesign.melody(for: first), [69, 74, 72, 69, 67, 64, 67, 72])
    }
}

final class ProgressUpgradeTests: XCTestCase {
    func testOldFilesStillLoad() throws {
        let old = #"{"level":5,"levelsSolved":4,"hintsUsed":1,"daily":{"2026-12-01":{"seconds":80,"hints":0}}}"#
        let data = try JSONDecoder().decode(ProgressData.self, from: Data(old.utf8))
        XCTAssertEqual(data.level, 5)
        XCTAssertEqual(data.levelsSolved, 4)
        XCTAssertEqual(data.daily["2026-12-01"]?.seconds, 80)
        XCTAssertEqual(data.needles, ProgressData.startingNeedles)
        XCTAssertFalse(data.seenPrologue)
        XCTAssertNil(data.run)
    }

    func testRoundTrip() throws {
        var data = ProgressData()
        data.level = 9
        data.needles = 1
        data.seenPrologue = true
        data.run = SavedRun(level: 9, path: [0, 1, 2], spools: 2)
        let decoded = try JSONDecoder().decode(ProgressData.self, from: JSONEncoder().encode(data))
        XCTAssertEqual(decoded, data)
    }

    func testNeedles() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        XCTAssertTrue(store.useNeedle())
        XCTAssertTrue(store.useNeedle())
        XCTAssertTrue(store.useNeedle())
        XCTAssertFalse(store.useNeedle())
        store.addNeedles(2)
        XCTAssertEqual(store.data.needles, 2)
    }

    func testFinishingAChapterFillsTheNeedleBox() {
        var seed = ProgressData()
        seed.level = 24
        let store = ProgressStore(fileURL: nil, seed: seed)
        XCTAssertTrue(store.recordLevel(24, hints: 0))
        XCTAssertEqual(store.data.needles, ProgressData.startingNeedles + ProgressData.needlesPerChapter)
        XCTAssertFalse(store.recordLevel(24, hints: 0))
    }

    func testFlawlessLevelsKeepTheirGoldStitch() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        store.recordLevel(1, hints: 0, flawless: true)
        store.recordLevel(2, hints: 1)
        XCTAssertTrue(store.isFlawless(1))
        XCTAssertFalse(store.isFlawless(2))
        // A later, messier replay doesn't take the stitch away.
        store.recordLevel(1, hints: 2, flawless: false)
        XCTAssertTrue(store.isFlawless(1))
    }

    func testFreeNeedleBoxesStopAtThreeADay() {
        var seed = ProgressData()
        seed.needles = 0
        let store = ProgressStore(fileURL: nil, seed: seed)
        XCTAssertEqual(store.freeBoxesLeft(today: "2026-12-10"), ProgressData.freeBoxesPerDay)
        for _ in 0..<ProgressData.freeBoxesPerDay {
            XCTAssertTrue(store.openFreeBox(today: "2026-12-10"))
        }
        XCTAssertFalse(store.openFreeBox(today: "2026-12-10"))
        XCTAssertEqual(store.freeBoxesLeft(today: "2026-12-10"), 0)
        XCTAssertEqual(store.data.needles, ProgressData.freeBoxesPerDay * ProgressData.needlesPerBox)
        // A new day opens three more.
        XCTAssertEqual(store.freeBoxesLeft(today: "2026-12-11"), ProgressData.freeBoxesPerDay)
        XCTAssertTrue(store.openFreeBox(today: "2026-12-11"))
        XCTAssertEqual(store.freeBoxesLeft(today: "2026-12-11"), ProgressData.freeBoxesPerDay - 1)
    }

    func testProgressFromBefore122StillLoads() throws {
        let old = #"{"level": 30, "needles": 4, "run": {"level": 30, "path": [0, 1], "spools": 0}}"#
        let data = try JSONDecoder().decode(ProgressData.self, from: Data(old.utf8))
        XCTAssertEqual(data.level, 30)
        XCTAssertEqual(data.flawless, [])
        XCTAssertEqual(data.freeBoxes, 0)
        XCTAssertEqual(data.run?.spools, 0)
    }

    func testLateDailiesFillTheQuiltButNotTheStreak() {
        let calendar = PackStore.dailyCalendar
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 12))!
        func key(_ back: Int) -> String {
            PackStore.dayKey(calendar.date(byAdding: .day, value: -back, to: today)!, calendar: calendar)
        }
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        store.recordDaily(key: key(1), seconds: 60, hints: 0)
        store.recordDaily(key: key(2), seconds: 60, hints: 0, late: true)
        store.recordDaily(key: key(3), seconds: 60, hints: 0)
        XCTAssertEqual(store.streak(today: today, calendar: calendar), 1)
        XCTAssertTrue(store.result(for: key(2))?.isLate ?? false)
        XCTAssertFalse(store.result(for: key(1))?.isLate ?? true)
        // A late patch still counts as a stitched day of the month, never as a streak day.
        let stats = SewingBox.stats(from: store.data, calendar: calendar)
        XCTAssertEqual(stats.dailyCount, 3)
        XCTAssertEqual(stats.bestStreak, 1)
    }

    func testNeedlePacksArriveOnce() {
        var seed = ProgressData()
        seed.needles = 0
        let store = ProgressStore(fileURL: nil, seed: seed)
        XCTAssertTrue(store.addPurchasedNeedles(NeedlePack.medium.needles, transaction: "2000000123"))
        XCTAssertFalse(store.addPurchasedNeedles(NeedlePack.medium.needles, transaction: "2000000123"))
        XCTAssertEqual(store.data.needles, 30)
        XCTAssertEqual(NeedlePack.allCases.map(\.needles), [10, 30, 80])
    }

    func testOldDailyResultsAreOnTime() throws {
        let old = #"{"daily": {"2026-12-08": {"seconds": 80, "hints": 1}}}"#
        let data = try JSONDecoder().decode(ProgressData.self, from: Data(old.utf8))
        XCTAssertEqual(data.daily["2026-12-08"]?.isLate, false)
        XCTAssertFalse(data.seenTangleTip)
        XCTAssertEqual(data.deliveredPurchases, [])
    }

    func testSavedRunClearsWhenTheLevelIsSolved() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        store.saveRun(level: 1, path: [0, 1], spools: 3)
        XCTAssertEqual(store.savedRun(for: 1)?.path, [0, 1])
        XCTAssertNil(store.savedRun(for: 2))
        store.recordLevel(1, hints: 0)
        XCTAssertNil(store.savedRun(for: 1))
    }
}

final class YarnTests: XCTestCase {
    func testOneYarnPerStoryChapter() {
        XCTAssertEqual(Yarn.all.count, 11)
        XCTAssertEqual(Set(Yarn.all.map(\.id)).count, Yarn.all.count)
        for n in 1...10 { XCTAssertNotNil(Yarn.earned(by: n), "chapter \(n)") }
        XCTAssertNil(Yarn.earned(by: 0))
        XCTAssertNil(Yarn.earned(by: 11))
    }

    func testOwnership() {
        let sage = Yarn.find("sage")
        XCTAssertTrue(Yarn.terracotta.isOwned(nextLevel: 1))
        XCTAssertFalse(sage.isOwned(nextLevel: 24))
        XCTAssertTrue(sage.isOwned(nextLevel: 25))
        XCTAssertEqual(Yarn.find("nope"), .terracotta)
    }

    func testChoosingNeedsOwnership() {
        var seed = ProgressData()
        seed.level = 10
        let store = ProgressStore(fileURL: nil, seed: seed)
        store.chooseYarn(Yarn.find("sage"))
        XCTAssertEqual(store.yarn, .terracotta)
        store.recordLevel(24, hints: 0)
        store.chooseYarn(Yarn.find("sage"))
        XCTAssertEqual(store.yarn.id, "sage")
    }

    func testOldFilesGetTerracotta() throws {
        let data = try JSONDecoder().decode(ProgressData.self, from: Data(#"{"level":3}"#.utf8))
        XCTAssertEqual(data.yarn, "terracotta")
    }
}

final class MonthQuiltTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return c
    }

    func testCalendarLayout() {
        let december = MonthQuilt(year: 2026, month: 12)
        XCTAssertEqual(december.dayCount(calendar: calendar), 31)
        XCTAssertEqual(december.leadingBlanks(calendar: calendar), 1) // 01.12.2026 is a Tuesday
        let february = MonthQuilt(year: 2027, month: 2)
        XCTAssertEqual(february.dayCount(calendar: calendar), 28)
        XCTAssertEqual(february.leadingBlanks(calendar: calendar), 0) // 01.02.2027 is a Monday
        XCTAssertEqual(december.key(day: 5), "2026-12-05")
        XCTAssertEqual(MonthQuilt(dayKey: "2027-03-09"), MonthQuilt(year: 2027, month: 3))
    }

    func testMonthsNewestFirst() {
        let results = ["2026-11-30": DailyResult(seconds: 60, hints: 0),
                       "2026-12-02": DailyResult(seconds: 60, hints: 0),
                       "2026-12-03": DailyResult(seconds: 60, hints: 0)]
        let today = calendar.date(from: DateComponents(year: 2027, month: 1, day: 2, hour: 12))!
        let months = MonthQuilt.months(with: results, today: today, calendar: calendar)
        XCTAssertEqual(months.map(\.id), ["2027-01", "2026-12", "2026-11"])
        XCTAssertEqual(MonthQuilt(year: 2026, month: 12).stitched(in: results), 2)
    }

    func testEveryDayKeyHasAPuzzle() {
        let store = PackStore(bundle: .main)
        XCTAssertNotNil(store.daily(forKey: "2026-12-05"))
        XCTAssertNotNil(store.daily(forKey: "2027-06-15"))
        XCTAssertNil(store.daily(forKey: "not-a-day"))
    }
}

final class TutorialTests: XCTestCase {
    func testGuideRunsFromButtonOneTowardButtonTwo() {
        let store = PackStore(bundle: .main)
        for n in 1...3 {
            guard let puzzle = store.level(n) else { return XCTFail("level \(n)") }
            let guide = PatchDesign.tutorialGuide(for: puzzle)
            XCTAssertEqual(guide.first, puzzle.startCell)
            XCTAssertGreaterThan(guide.count, 1)
            XCTAssertLessThanOrEqual(guide.count, 6)
            XCTAssertEqual(Array(puzzle.solution.prefix(guide.count)), guide)
            if guide.count < 6 { XCTAssertEqual(puzzle.numbers[guide.last!], 2) }
        }
    }

    func testPointAlongPolyline() {
        let points = [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 0), CGPoint(x: 10, y: 10)]
        XCTAssertEqual(TutorialHand.point(along: points, at: 0), CGPoint(x: 0, y: 0))
        XCTAssertEqual(TutorialHand.point(along: points, at: 0.5), CGPoint(x: 10, y: 0))
        XCTAssertEqual(TutorialHand.point(along: points, at: 0.75), CGPoint(x: 10, y: 5))
        XCTAssertEqual(TutorialHand.point(along: points, at: 1), CGPoint(x: 10, y: 10))
    }
}

final class MonetizationTests: XCTestCase {
    func testInterstitialPolicy() {
        let v = RemoteValues.standard
        XCTAssertFalse(AdPolicy.interstitialAllowed(level: 10, noAds: false, secondsSinceLast: 600, levelsSinceLast: 5, values: v))
        XCTAssertTrue(AdPolicy.interstitialAllowed(level: 11, noAds: false, secondsSinceLast: 90, levelsSinceLast: 3, values: v))
        XCTAssertFalse(AdPolicy.interstitialAllowed(level: 11, noAds: false, secondsSinceLast: 89, levelsSinceLast: 3, values: v))
        XCTAssertFalse(AdPolicy.interstitialAllowed(level: 30, noAds: false, secondsSinceLast: 600, levelsSinceLast: 2, values: v))
        // Slow levels: two minutes pass within one level, but the second level is still owed.
        XCTAssertFalse(AdPolicy.interstitialAllowed(level: 40, noAds: false, secondsSinceLast: 600, levelsSinceLast: 1, values: v))
        XCTAssertFalse(AdPolicy.interstitialAllowed(level: 50, noAds: true, secondsSinceLast: 600, levelsSinceLast: 5, values: v))
    }

    func testAdsWaitForTrackingDecision() {
        XCTAssertFalse(AdPolicy.mayStartAds(tracking: .notDetermined))
        XCTAssertTrue(AdPolicy.mayStartAds(tracking: .authorized))
        XCTAssertTrue(AdPolicy.mayStartAds(tracking: .denied))
        XCTAssertTrue(AdPolicy.allowsPersonalizedAds(tracking: .authorized))
        XCTAssertFalse(AdPolicy.allowsPersonalizedAds(tracking: .denied))
        XCTAssertFalse(AdPolicy.allowsPersonalizedAds(tracking: .notDetermined))
    }

    func testInterstitialPreloadAndFreshness() {
        XCTAssertFalse(AdPolicy.preloadsInterstitial(level: 9, noAds: false, values: .standard))
        XCTAssertTrue(AdPolicy.preloadsInterstitial(level: 10, noAds: false, values: .standard))
        XCTAssertFalse(AdPolicy.preloadsInterstitial(level: 30, noAds: true))
        let loaded = Date(timeIntervalSince1970: 0)
        XCTAssertTrue(AdPolicy.isFresh(loadedAt: loaded, now: loaded.addingTimeInterval(54 * 60)))
        XCTAssertFalse(AdPolicy.isFresh(loadedAt: loaded, now: loaded.addingTimeInterval(55 * 60)))
    }

    func testLeaderboardScore() {
        XCTAssertEqual(GameCenter.leaderboardScore(seconds: 95, needles: 0), 95)
        XCTAssertEqual(GameCenter.leaderboardScore(seconds: 95, needles: 2), 155)
        XCTAssertEqual(GameCenter.leaderboardScore(seconds: 0, needles: 0), 1)
        XCTAssertEqual(GameCenter.dailyBoard, "com.keremsekerci.snakedoku.daily_time")
        XCTAssertEqual(Store.noAdsID, "com.keremsekerci.snakedoku.noads")
    }

    func testDailyDayFollowsUTC() {
        let iso = ISO8601DateFormatter()
        // 01:30 in Istanbul on 05.12 is still 04.12 in UTC.
        let lateIstanbul = iso.date(from: "2026-12-04T22:30:00Z")!
        XCTAssertEqual(PackStore.dayKey(lateIstanbul), "2026-12-04")
        let afterReset = iso.date(from: "2026-12-05T00:00:01Z")!
        XCTAssertEqual(PackStore.dayKey(afterReset), "2026-12-05")
        XCTAssertEqual(PackStore.dailyCalendar.timeZone.secondsFromGMT(), 0)
        XCTAssertEqual(PackStore.dayKey(PackStore.date(fromKey: "2027-01-31")!), "2027-01-31")
    }
}

final class EngagementTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return c
    }

    func testReminderPlanCountsFromTheLastVisit() {
        let morning = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 8))!
        let open = Reminders.plan(Reminders.Context(), now: morning, hour: 19, calendar: calendar)
        XCTAssertEqual(open.map(\.kind), [.daily, .daily, .cat, .quilt, .chapter, .last])
        XCTAssertEqual(open.map { calendar.component(.day, from: $0.date) }, [8, 9, 10, 11, 13, 15])
        XCTAssertTrue(open.allSatisfy { calendar.component(.hour, from: $0.date) == 19 })

        var solved = Reminders.Context()
        solved.solvedToday = true
        solved.patchesToMemory = 3
        let after = Reminders.plan(solved, now: morning, hour: 19, calendar: calendar)
        XCTAssertEqual(after.map(\.kind), [.daily, .cat, .chapter, .quilt, .last])
        XCTAssertEqual(calendar.component(.day, from: after[0].date), 9)
    }

    func testStreakNudgeComesBeforeThePatchCloses() {
        var risky = Reminders.Context()
        risky.streak = 3
        // Istanbul: the patch closes at 03:00, so the nudge moves to 20:00 the same evening.
        let istanbul = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 8))!
        let first = Reminders.plan(risky, now: istanbul, hour: 19, calendar: calendar)[0]
        XCTAssertEqual(first.kind, .streak)
        XCTAssertEqual(calendar.component(.hour, from: first.date), 20)
        XCTAssertEqual(calendar.component(.day, from: first.date), 8)
        // Los Angeles: the patch closes at 16:00, so the nudge comes at 13:00.
        var la = Calendar(identifier: .gregorian)
        la.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let laMorning = la.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 8))!
        let laFirst = Reminders.plan(risky, now: laMorning, hour: 19, calendar: la)[0]
        XCTAssertEqual(laFirst.kind, .streak)
        XCTAssertEqual(la.component(.hour, from: laFirst.date), 13)
        XCTAssertLessThan(laFirst.date, Reminders.dailyReset(after: laMorning))
    }

    func testReviewWaitsForAQuietWin() {
        let suite = "ReviewMomentsTests"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        let version = "1.3"

        func due(solves: Int, level: Int?, ad: Bool = false, competing: Bool = false, now: Date, ver: String = "1.3") -> Bool {
            ReviewMoments.isDueNow(levelsSolved: solves, level: level, adWillShow: ad, competingPrompt: competing,
                                   now: now, version: ver, defaults: defaults)
        }

        XCTAssertFalse(due(solves: 0, level: 1, now: day))
        XCTAssertFalse(due(solves: 8, level: 8, now: day))
        XCTAssertFalse(due(solves: 8, level: 3, now: day.addingTimeInterval(ReviewMoments.minimumAge)))
        XCTAssertFalse(due(solves: 7, level: 9, now: day.addingTimeInterval(ReviewMoments.minimumAge)))
        XCTAssertFalse(due(solves: 8, level: 9, ad: true, now: day.addingTimeInterval(ReviewMoments.minimumAge)))
        XCTAssertFalse(due(solves: 8, level: 9, competing: true, now: day.addingTimeInterval(ReviewMoments.minimumAge)))
        XCTAssertTrue(due(solves: 8, level: 9, now: day.addingTimeInterval(ReviewMoments.minimumAge)))
        XCTAssertTrue(due(solves: 8, level: nil, now: day.addingTimeInterval(ReviewMoments.minimumAge)))

        ReviewMoments.markAsked(now: day.addingTimeInterval(ReviewMoments.minimumAge), version: version, defaults: defaults)
        XCTAssertFalse(due(solves: 12, level: 12, now: day.addingTimeInterval(ReviewMoments.minimumAge + 86_400), ver: version))
        XCTAssertFalse(due(solves: 12, level: 12, now: day.addingTimeInterval(ReviewMoments.minimumAge + 86_400), ver: "1.4"))
        let later = day.addingTimeInterval(ReviewMoments.minimumAge + ReviewMoments.cooldown)
        XCTAssertFalse(due(solves: 20, level: 20, ad: true, now: later, ver: "1.4"))
        XCTAssertTrue(due(solves: 20, level: 20, now: later, ver: "1.4"))
    }

    func testReviewUpdateTreatsEngagedPlayersAsPastTheWait() {
        let suite = "ReviewMomentsUpdateTests"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertTrue(ReviewMoments.isDueNow(levelsSolved: 30, level: 12, adWillShow: false, competingPrompt: false,
                                             now: now, version: "1.4", defaults: defaults))
        let first = defaults.double(forKey: ReviewMoments.firstLaunchKey)
        XCTAssertEqual(now.timeIntervalSince1970 - first, ReviewMoments.minimumAge, accuracy: 0.001)
    }

    func testReviewLegacyAskCountsForThisVersion() {
        let suite = "ReviewMomentsLegacyTests"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: "reviewAskedLevel")
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertFalse(ReviewMoments.isDueNow(levelsSolved: 20, level: 12, adWillShow: false, competingPrompt: false,
                                              now: now, version: "1.3", defaults: defaults))
        XCTAssertEqual(defaults.string(forKey: ReviewMoments.askedVersionKey), "1.3")
    }

    func testReviewRulesArePure() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var decision = ReviewMoments.Decision(
            levelsSolved: 8, level: 9, firstLaunch: now.addingTimeInterval(-ReviewMoments.minimumAge),
            now: now, version: "1.3", askedVersion: nil, askedAt: nil,
            adWillShow: false, competingPrompt: false, screenshotMode: false)
        XCTAssertTrue(ReviewMoments.isDue(decision))
        decision.screenshotMode = true
        XCTAssertFalse(ReviewMoments.isDue(decision))
        decision.screenshotMode = false
        decision.askedVersion = "1.3"
        XCTAssertFalse(ReviewMoments.isDue(decision))
    }

    func testReminderHourFollowsThePlayer() {
        XCTAssertEqual(Reminders.preferredHour([]), 19)
        XCTAssertEqual(Reminders.preferredHour([8, 8, 8]), 9)
        XCTAssertEqual(Reminders.preferredHour([23, 22]), 21)
        XCTAssertEqual(Reminders.preferredHour([10, 20, 12]), 12)
    }

    func testReminderCopyNamesTheMemory() {
        var context = Reminders.Context()
        context.patchesToMemory = 1
        context.chapterTitle = "Grandpa's boat"
        let text = Reminders.copy(.chapter, context, closes: Date())
        XCTAssertFalse(text.title.isEmpty)
        XCTAssertTrue(text.body.contains("Grandpa's boat"))
    }

    func testBlinkOnlyWhileIdle() {
        let blinkTime = Date(timeIntervalSinceReferenceDate: 8.1)
        let openTime = Date(timeIntervalSinceReferenceDate: 9.0)
        XCTAssertEqual(BoardView.mood(.normal, at: blinkTime, idle: true), .blink)
        XCTAssertEqual(BoardView.mood(.normal, at: openTime, idle: true), .normal)
        XCTAssertEqual(BoardView.mood(.normal, at: blinkTime, idle: false), .normal)
        XCTAssertEqual(BoardView.mood(.tangled, at: blinkTime, idle: true), .tangled)
    }

    func testShareLinkPointsAtTheStore() {
        XCTAssertEqual(AppLinks.appStore.absoluteString, "https://apps.apple.com/app/id6843124768")
    }
}

final class DeepLinkTests: XCTestCase {
    func testEventLinkOpensSewingBox() {
        XCTAssertEqual(DeepLink.route(for: URL(string: "purlyarn://sewing-box")!), .sewingBox)
        XCTAssertEqual(DeepLink.route(for: URL(string: "PURLYARN://Sewing-Box")!), .sewingBox)
        XCTAssertEqual(DeepLink.route(for: URL(string: "purlyarn://album")!), .album)
        XCTAssertNil(DeepLink.route(for: URL(string: "purlyarn://unknown")!))
        XCTAssertNil(DeepLink.route(for: URL(string: "https://example.com/sewing-box")!))
    }
}

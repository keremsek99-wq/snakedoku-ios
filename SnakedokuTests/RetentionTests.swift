import XCTest
@testable import Snakedoku

/// 1.5: the gold thread, tacks (teyel) and the switches that turn the economy parts off.
final class RetentionTests: XCTestCase {
    private let calendar = PackStore.dailyCalendar

    /// 16 December 2026, noon UTC.
    private var today: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 12))!
    }

    private func key(_ daysAgo: Int) -> String {
        PackStore.dayKey(calendar.date(byAdding: .day, value: -daysAgo, to: today)!)
    }

    // MARK: Gold thread

    func testGoldThreadPaysAtThreeFiveAndEveryTen() {
        XCTAssertEqual((0...21).map(GoldThread.needles(at:)),
                       [0, 0, 0, 1, 0, 2, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0])
        XCTAssertEqual(GoldThread.nextReward(after: 0), 3)
        XCTAssertEqual(GoldThread.nextReward(after: 3), 5)
        XCTAssertEqual(GoldThread.nextReward(after: 4), 5)
        XCTAssertEqual(GoldThread.nextReward(after: 5), 10)
        XCTAssertEqual(GoldThread.nextReward(after: 10), 20)
        XCTAssertEqual(GoldThread.nextReward(after: 27), 30)
    }

    func testGoldThreadGrowsOnFlawlessFirstSolvesAndPays() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        let start = store.data.needles
        var paid = 0
        for level in 10..<15 {
            let step = store.recordGoldThread(level: level, flawless: true, firstTime: true, paysNeedles: true)
            XCTAssertEqual(step?.after, level - 9)
            paid += step?.needles ?? 0
        }
        XCTAssertEqual(store.data.goldThread, 5)
        XCTAssertEqual(store.data.goldThreadBest, 5)
        XCTAssertEqual(paid, 3, "+1 at 3, +2 at 5")
        XCTAssertEqual(store.data.needles, start + 3)
    }

    func testGoldThreadSnapsAndKeepsItsBest() {
        var seed = ProgressData()
        seed.goldThread = 4
        seed.goldThreadBest = 4
        let store = ProgressStore(fileURL: nil, seed: seed)
        let step = store.recordGoldThread(level: 30, flawless: false, firstTime: true, paysNeedles: true)
        XCTAssertEqual(step, GoldThreadStep(before: 4, after: 0, needles: 0))
        XCTAssertTrue(step?.snapped ?? false)
        XCTAssertEqual(store.data.goldThread, 0)
        XCTAssertEqual(store.data.goldThreadBest, 4)
    }

    func testTutorialChapterAndReplaysLeaveTheThreadAlone() {
        var seed = ProgressData()
        seed.goldThread = 6
        let store = ProgressStore(fileURL: nil, seed: seed)
        XCTAssertNil(store.recordGoldThread(level: 9, flawless: false, firstTime: true, paysNeedles: true))
        XCTAssertNil(store.recordGoldThread(level: 40, flawless: false, firstTime: false, paysNeedles: true))
        XCTAssertEqual(store.data.goldThread, 6)
    }

    func testNeedleSwitchOffStillGrowsTheThread() {
        var seed = ProgressData()
        seed.goldThread = 2
        let store = ProgressStore(fileURL: nil, seed: seed)
        let before = store.data.needles
        let step = store.recordGoldThread(level: 20, flawless: true, firstTime: true, paysNeedles: false)
        XCTAssertEqual(step?.after, 3)
        XCTAssertEqual(step?.needles, 0)
        XCTAssertEqual(store.data.needles, before)
    }

    // MARK: Help (1.5.1)

    // MARK: - Patch buttons (1.5.1 visuals)

    private func grade(spools: Int = 3, boss: Bool = false, needles: Int = 0, restored: Bool = false) -> SolveGrade {
        SolveGrade(spoolsLeft: spools, spoolsPerLevel: 3, isBoss: boss, needlesUsed: needles, restoredSpool: restored)
    }

    func testAFlawlessSolveSewsTheGoldStitchAndTheGrownThread() {
        let step = GoldThreadStep(before: 4, after: 5, needles: 2)
        let tokens = PatchTokens.make(grade: grade(), kind: .regular, firstSolve: true, step: step)
        XCTAssertEqual(tokens.map(\.kind), [.goldStitch, .goldThread])
        XCTAssertEqual(tokens[0].status, .earned)
        XCTAssertEqual(tokens[1].status, .earned)
        XCTAssertEqual(tokens[1].length, 5)
        XCTAssertEqual(tokens[1].needles, 2)
    }

    func testHelpLeavesEveryButtonEmptyAndTheThreadHeld() {
        let step = GoldThreadStep(before: 4, after: 4, needles: 0, held: true)
        let tokens = PatchTokens.make(grade: grade(boss: true, needles: 1), kind: .hard, firstSolve: true, step: step)
        XCTAssertEqual(tokens.map(\.kind), [.goldStitch, .goldThread, .hardPatch])
        XCTAssertEqual(tokens[0], PatchToken(kind: .goldStitch, status: .missed, reason: .help))
        XCTAssertEqual(tokens[1], PatchToken(kind: .goldThread, status: .held, reason: .help, length: 4))
        XCTAssertEqual(tokens[2], PatchToken(kind: .hardPatch, status: .missed, reason: .help))
        // A spool brought back with an ad is help too.
        let restored = PatchTokens.make(grade: grade(restored: true), kind: .regular, firstSolve: true, step: nil)
        XCTAssertEqual(restored, [PatchToken(kind: .goldStitch, status: .missed, reason: .help)])
    }

    func testALostSpoolSnapsTheShownThreadAndNamesTheSpools() {
        let step = GoldThreadStep(before: 6, after: 0, needles: 0)
        let tokens = PatchTokens.make(grade: grade(spools: 2), kind: .regular, firstSolve: true, step: step)
        XCTAssertEqual(tokens, [PatchToken(kind: .goldStitch, status: .missed, reason: .spools),
                                PatchToken(kind: .goldThread, status: .missed, reason: .snapped, length: 6)])
        // A thread too short to be on screen gets no button when it snaps.
        let short = PatchTokens.make(grade: grade(spools: 2), kind: .regular, firstSolve: true,
                                     step: GoldThreadStep(before: 2, after: 0, needles: 0))
        XCTAssertEqual(short.map(\.kind), [.goldStitch])
    }

    func testHardPatchButtonsOnlyOnTheFirstSolve() {
        let first = PatchTokens.make(grade: grade(spools: 1, boss: true), kind: .veryhard, firstSolve: true, step: nil)
        XCTAssertEqual(first, [PatchToken(kind: .goldStitch, status: .earned),
                               PatchToken(kind: .veryHardPatch, status: .earned, needles: 2)])
        let replay = PatchTokens.make(grade: grade(boss: true), kind: .hard, firstSolve: false, step: nil)
        XCTAssertEqual(replay.map(\.kind), [.goldStitch])
    }

    func testHelpCostsTheGoldStitchButNotTheSpools() {
        let clean = SolveGrade(spoolsLeft: 3, spoolsPerLevel: 3, isBoss: false, needlesUsed: 0, restoredSpool: false)
        XCTAssertTrue(clean.goldStitch)
        let needle = SolveGrade(spoolsLeft: 3, spoolsPerLevel: 3, isBoss: false, needlesUsed: 1, restoredSpool: false)
        XCTAssertTrue(needle.keptSpools)
        XCTAssertFalse(needle.goldStitch)
        let restored = SolveGrade(spoolsLeft: 3, spoolsPerLevel: 3, isBoss: false, needlesUsed: 0, restoredSpool: true)
        XCTAssertFalse(restored.goldStitch)
        let tangled = SolveGrade(spoolsLeft: 2, spoolsPerLevel: 3, isBoss: false, needlesUsed: 0, restoredSpool: false)
        XCTAssertFalse(tangled.keptSpools)
        XCTAssertFalse(tangled.goldStitch)
    }

    func testHardPatchesPayOnlyWithoutANeedle() {
        let alone = SolveGrade(spoolsLeft: 1, spoolsPerLevel: 3, isBoss: true, needlesUsed: 0, restoredSpool: false)
        XCTAssertTrue(alone.goldStitch, "a hard patch forgives lost spools")
        XCTAssertEqual(alone.bossNeedles(.hard), 1)
        XCTAssertEqual(alone.bossNeedles(.veryhard), 2)
        let helped = SolveGrade(spoolsLeft: 3, spoolsPerLevel: 3, isBoss: true, needlesUsed: 2, restoredSpool: false)
        XCTAssertFalse(helped.goldStitch)
        XCTAssertEqual(helped.bossNeedles(.veryhard), 0)
    }

    func testAHelpedSolveHoldsTheThreadAndPaysNothing() {
        var seed = ProgressData()
        seed.goldThread = 4
        let store = ProgressStore(fileURL: nil, seed: seed)
        let before = store.data.needles
        let step = store.recordGoldThread(level: 40, flawless: true, assisted: true, firstTime: true, paysNeedles: true)
        XCTAssertEqual(step, GoldThreadStep(before: 4, after: 4, needles: 0, held: true))
        XCTAssertFalse(step?.snapped ?? true)
        XCTAssertEqual(store.data.goldThread, 4)
        XCTAssertEqual(store.data.needles, before, "the 5 would have paid +2; help pays nothing")
        // The next clean solve picks up where it waited.
        XCTAssertEqual(store.recordGoldThread(level: 41, flawless: true, firstTime: true, paysNeedles: true)?.needles, 2)
    }

    func testTheBreakSwitchSnapsAHelpedThread() {
        var seed = ProgressData()
        seed.goldThread = 6
        let store = ProgressStore(fileURL: nil, seed: seed)
        let step = store.recordGoldThread(level: 40, flawless: true, assisted: true, firstTime: true,
                                          paysNeedles: true, assistBreaks: true)
        XCTAssertEqual(step?.after, 0)
        XCTAssertTrue(step?.snapped ?? false)
        XCTAssertFalse(step?.held ?? true)
    }

    func testALostSpoolSnapsTheThreadEvenWithHelp() {
        var seed = ProgressData()
        seed.goldThread = 5
        let store = ProgressStore(fileURL: nil, seed: seed)
        XCTAssertEqual(store.recordGoldThread(level: 40, flawless: false, assisted: true, firstTime: true, paysNeedles: true)?.after, 0)
    }

    // MARK: Tacks

    func testEveryFifthOnTimeDailyGivesATackUpToTwo() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        var earned: [Int] = []
        for day in 0..<16 {
            store.recordDaily(key: key(30 - day), seconds: 60, hints: 0)
            earned.append(store.newTeyels)
        }
        XCTAssertEqual(earned.enumerated().filter { $0.element > 0 }.map(\.offset), [4, 9])
        XCTAssertEqual(store.data.teyels, Teyel.cap)
        XCTAssertEqual(store.data.teyelsGranted, 3, "the 15th daily was due a tack but the box was full")
    }

    func testLateDailiesEarnNoTacks() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        for day in 0..<5 {
            store.recordDaily(key: key(40 - day), seconds: 60, hints: 0, late: true)
        }
        XCTAssertEqual(store.data.teyels, 0)
        XCTAssertEqual(store.newTeyels, 0)
    }

    func testOlderProgressFilesGetNoBackdatedTacks() throws {
        var old = ProgressData()
        for day in 1...12 { old.daily[key(day)] = DailyResult(seconds: 60, hints: 0) }
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as! [String: Any]
        for field in ["teyels", "teyelDays", "teyelsGranted", "goldThread", "goldThreadBest", "seenGoldThreadTip", "seenHardIntro"] {
            json[field] = nil
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("progress-\(UUID().uuidString).json")
        try JSONSerialization.data(withJSONObject: json).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let store = ProgressStore(fileURL: url)
        XCTAssertEqual(store.data.teyels, 0)
        XCTAssertEqual(store.data.teyelsGranted, 2)
        store.recordDaily(key: key(0), seconds: 60, hints: 0)
        XCTAssertEqual(store.data.teyels, 0, "13 dailies: the next tack comes at 15")
    }

    func testATackHoldsOneMissedDay() {
        var seed = ProgressData()
        for day in 2...5 { seed.daily[key(day)] = DailyResult(seconds: 60, hints: 0) }
        seed.teyels = 1
        let store = ProgressStore(fileURL: nil, seed: seed)
        XCTAssertEqual(store.streak(today: today), 0, "yesterday was missed")
        XCTAssertEqual(store.mendStreak(today: today), 1)
        XCTAssertEqual(store.data.teyels, 0)
        XCTAssertTrue(store.data.teyelDays.contains(key(1)))
        XCTAssertEqual(store.streak(today: today), 4, "a tacked day holds the streak without adding to it")
        store.recordDaily(key: key(0), seconds: 60, hints: 0)
        XCTAssertEqual(store.streak(today: today), 5)
        XCTAssertEqual(store.mendStreak(today: today), 0, "nothing left to mend")
    }

    func testTwoMissedDaysNeedTwoTacks() {
        var seed = ProgressData()
        for day in 3...6 { seed.daily[key(day)] = DailyResult(seconds: 60, hints: 0) }
        seed.teyels = 1
        let one = ProgressStore(fileURL: nil, seed: seed)
        XCTAssertEqual(one.mendStreak(today: today), 0)
        XCTAssertEqual(one.data.teyels, 1, "a tack is not spent on a streak it cannot hold")

        seed.teyels = 2
        let two = ProgressStore(fileURL: nil, seed: seed)
        XCTAssertEqual(two.mendStreak(today: today), 2)
        XCTAssertEqual(two.streak(today: today), 4)
    }

    func testNoTackIsSpentWithoutAStreakBehindTheGap() {
        var seed = ProgressData()
        seed.teyels = 2
        let store = ProgressStore(fileURL: nil, seed: seed)
        XCTAssertEqual(store.mendStreak(today: today), 0)
        XCTAssertEqual(store.data.teyels, 2)
    }

    func testBestStreakBridgesTackedDays() {
        let days: Set<Date> = Set([1, 2, 4, 5, 6].map { calendar.startOfDay(for: calendar.date(byAdding: .day, value: -$0, to: today)!) })
        let tacked: Set<Date> = [calendar.startOfDay(for: calendar.date(byAdding: .day, value: -3, to: today)!)]
        XCTAssertEqual(SewingBox.longestRun(days, calendar: calendar), 3)
        XCTAssertEqual(SewingBox.longestRun(days, bridges: tacked, calendar: calendar), 5)
    }

    func testStreakMilestones() {
        XCTAssertEqual((1...400).filter(StreakMilestone.isMilestone), [7, 30, 100, 200, 300, 400])
    }

    func testWeekThreadStartsOnMonday() {
        var daily: [String: DailyResult] = [:]
        daily[key(2)] = DailyResult(seconds: 60, hints: 0)   // Monday 14 December
        daily[key(3)] = DailyResult(seconds: 60, hints: 0)   // Sunday, last week
        let marks = WeekThread.marks(daily: daily, tacked: [key(1)], today: today)
        XCTAssertEqual(marks, [.stitched, .tacked, .today, .open, .open, .open, .open])
    }

    /// Small phones give the week row's height back from the quilt (1.5).
    func testQuiltCellShrinksOnlyOnSmallPhones() {
        XCTAssertEqual(HomeView.quiltCell(for: 873), 58)   // Pro Max
        XCTAssertEqual(HomeView.quiltCell(for: 761), 50)   // iPhone 15/16 with the week row
        XCTAssertEqual(HomeView.quiltCell(for: 647), 40)   // SE without the week row
        XCTAssertEqual(HomeView.quiltCell(for: 615), 36)   // SE with the week row
    }

    // MARK: Switches

    func testRemoteSwitchesDefaultOnAndCanBeTurnedOff() throws {
        let missing = try JSONDecoder().decode(RemoteValues.self, from: Data("{}".utf8))
        XCTAssertTrue(missing.goldThreadNeedles)
        XCTAssertTrue(missing.spoolRestoreAd)
        XCTAssertFalse(missing.assistBreaksThread)
        let off = try JSONDecoder().decode(RemoteValues.self,
                                           from: Data(#"{"goldThreadNeedles": false, "spoolRestoreAd": false}"#.utf8))
        XCTAssertFalse(off.goldThreadNeedles)
        XCTAssertFalse(off.spoolRestoreAd)
    }

    func testBundledRemoteConfigKeepsBothOn() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Config/remote.json")
        guard let raw = try? Data(contentsOf: url) else { throw XCTSkip("Config/remote.json is not reachable from the simulator") }
        let values = try JSONDecoder().decode(RemoteValues.self, from: raw)
        XCTAssertTrue(values.goldThreadNeedles)
        XCTAssertTrue(values.spoolRestoreAd)
        XCTAssertFalse(values.assistBreaksThread)
    }
}

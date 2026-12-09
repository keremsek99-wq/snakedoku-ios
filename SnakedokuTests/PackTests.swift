import XCTest
@testable import Snakedoku

final class PackTests: XCTestCase {
    private let store = PackStore(bundle: .main)

    func testPacksLoad() {
        XCTAssertEqual(store.levels.count, 1000)
        XCTAssertGreaterThan(store.dailies.count, 700)
    }

    func testEveryLevelSolutionPlaysThrough() {
        for puzzle in store.levels {
            assertPlayable(puzzle)
        }
    }

    func testEveryDailySolutionPlaysThrough() {
        for key in store.dailyKeys {
            guard let puzzle = store.dailies[key] else { return XCTFail("missing \(key)") }
            assertPlayable(puzzle)
        }
    }

    func testDailyDatesAreContiguous() {
        let calendar = Calendar(identifier: .gregorian)
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        var previous: Date?
        for key in store.dailyKeys {
            guard let date = formatter.date(from: key) else { return XCTFail("bad key \(key)") }
            if let previous {
                XCTAssertEqual(calendar.dateComponents([.day], from: previous, to: date).day, 1, key)
            }
            previous = date
        }
    }

    /// After the intro, each tier's puzzles get harder along the ladder, so no early
    /// level is a wall (pipeline/build_packs.py order_ladder).
    func testLadderRampsWithinEachTier() {
        var last: [Tier: Int] = [:]
        for puzzle in store.levels.dropFirst(12) {
            XCTAssertGreaterThanOrEqual(puzzle.effort, last[puzzle.tier] ?? 0, puzzle.id)
            last[puzzle.tier] = puzzle.effort
        }
    }

    func testLevelsBeyondLadderStillResolve() {
        XCTAssertNotNil(store.level(1))
        XCTAssertNotNil(store.level(1000))
        XCTAssertNotNil(store.level(5000))
        XCTAssertEqual(store.level(1001)?.id, store.level(201)?.id)
    }

    func testDailyFallbackPastRange() {
        let far = Calendar.current.date(from: DateComponents(year: 2031, month: 3, day: 9))!
        XCTAssertNotNil(store.daily(for: far))
    }

    private func assertPlayable(_ puzzle: Puzzle, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(puzzle.solution.count, puzzle.cellCount, puzzle.id, file: file, line: line)
        XCTAssertEqual(puzzle.solution.first, puzzle.startCell, puzzle.id, file: file, line: line)
        XCTAssertEqual(puzzle.solution.last, puzzle.endCell, puzzle.id, file: file, line: line)
        let numbers = puzzle.numbers.values.sorted()
        XCTAssertEqual(numbers, Array(1...numbers.count), puzzle.id, file: file, line: line)
        var board = PathBoard(puzzle: puzzle)
        for cell in puzzle.solution.dropFirst() {
            let step = board.move(to: cell)
            if step == .ignored || step == .blocked {
                return XCTFail("\(puzzle.id): step to \(cell) was \(step)", file: file, line: line)
            }
        }
        XCTAssertTrue(board.isSolved, puzzle.id, file: file, line: line)
    }
}

final class ProgressStoreTests: XCTestCase {
    func testStreakCountsBackFromToday() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var data = ProgressData()
        for offset in 0...3 {
            let day = calendar.date(byAdding: .day, value: -offset, to: today)!
            data.daily[PackStore.dayKey(day)] = DailyResult(seconds: 60, hints: 0)
        }
        let store = ProgressStore(fileURL: nil, seed: data)
        XCTAssertEqual(store.streak(today: today), 4)
    }

    func testStreakSurvivesUntilTodayIsPlayed() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var data = ProgressData()
        for offset in 1...2 {
            let day = calendar.date(byAdding: .day, value: -offset, to: today)!
            data.daily[PackStore.dayKey(day)] = DailyResult(seconds: 60, hints: 0)
        }
        let store = ProgressStore(fileURL: nil, seed: data)
        XCTAssertEqual(store.streak(today: today), 2)
    }

    func testLevelProgressOnlyMovesForward() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        store.recordLevel(1, hints: 0)
        store.recordLevel(2, hints: 1)
        store.recordLevel(1, hints: 0)
        XCTAssertEqual(store.data.level, 3)
        XCTAssertEqual(store.data.levelsSolved, 3)
        XCTAssertEqual(store.data.hintsUsed, 1)
    }

    func testFirstDailyResultIsKept() {
        let store = ProgressStore(fileURL: nil, seed: ProgressData())
        store.recordDaily(key: "2026-12-07", seconds: 80, hints: 0)
        store.recordDaily(key: "2026-12-07", seconds: 40, hints: 0)
        XCTAssertEqual(store.result(for: "2026-12-07")?.seconds, 80)
    }
}

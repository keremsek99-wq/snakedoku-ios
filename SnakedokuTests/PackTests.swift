import XCTest
@testable import Snakedoku

final class PackTests: XCTestCase {
    private let store = PackStore(bundle: .main)

    func testPacksLoad() {
        // 1.4: the 1,000 original boards stay, re-slotted, plus boards with sewing-box pieces.
        XCTAssertGreaterThanOrEqual(store.levels.count, 1000)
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
        // Original boards only: 1.4's new boards (pieces, very hard) have their own scale.
        for puzzle in store.levels.dropFirst(12) where puzzle.pieces.isEmpty && puzzle.kind != .veryhard {
            XCTAssertGreaterThanOrEqual(puzzle.effort, last[puzzle.tier] ?? 0, puzzle.id)
            last[puzzle.tier] = puzzle.effort
        }
    }

    func testLevelsBeyondLadderStillResolve() {
        XCTAssertNotNil(store.level(1))
        XCTAssertNotNil(store.level(1000))
        XCTAssertNotNil(store.level(5000))
        XCTAssertEqual(store.level(store.levels.count + 1)?.id, store.level(201)?.id)
    }

    func testDailyFallbackPastRange() {
        let far = Calendar.current.date(from: DateComponents(year: 2031, month: 3, day: 9))!
        XCTAssertNotNil(store.daily(for: far))
    }

    private func assertPlayable(_ puzzle: Puzzle, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(puzzle.solution.count, puzzle.openCount, puzzle.id, file: file, line: line)
        XCTAssertEqual(puzzle.solution.first, puzzle.startCell, puzzle.id, file: file, line: line)
        XCTAssertEqual(puzzle.solution.last, puzzle.endCell, puzzle.id, file: file, line: line)
        let numbers = puzzle.numbers.values.sorted()
        XCTAssertEqual(numbers, Array(1...numbers.count), puzzle.id, file: file, line: line)
        var board = PathBoard(puzzle: puzzle)
        for cell in puzzle.solution.dropFirst() {
            // A needle hole already pulled the line through to its partner.
            if cell == board.head { continue }
            let step = board.move(to: cell)
            if step == .ignored || step == .blocked {
                return XCTFail("\(puzzle.id): step to \(cell) was \(step)", file: file, line: line)
            }
        }
        XCTAssertTrue(board.isSolved, puzzle.id, file: file, line: line)
    }

    /// 1.4 rhythm: every 10th level from 50 is a hard patch, every 30th a very hard one,
    /// and the two after either are breathers. Levels 1-48 are the 1.3 boards.
    func testRhythm() {
        for (index, puzzle) in store.levels.enumerated() where index >= 48 {
            let n = index + 1
            if n % 30 == 0 {
                XCTAssertEqual(puzzle.kind, .veryhard, puzzle.id)
            } else if n % 10 == 0 {
                XCTAssertEqual(puzzle.kind, .hard, puzzle.id)
            } else if n % 10 == 1 || n % 10 == 2 {
                XCTAssertEqual(puzzle.kind, .breather, puzzle.id)
            }
        }
    }

    /// Each of chapters 3-6 teaches one piece on its first three ordinary levels.
    func testEachPieceIsTaughtThreeTimes() {
        for piece in SewingPiece.allCases {
            let teach = store.levels.filter { $0.kind == .teach && $0.piece == piece }
            XCTAssertEqual(teach.count, 3, piece.rawValue)
            XCTAssertTrue(teach.allSatisfy { $0.pieces == [piece] }, piece.rawValue)
        }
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

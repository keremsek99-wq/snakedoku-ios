import XCTest
@testable import Snakedoku

final class PathBoardTests: XCTestCase {
    /// 2x3 grid
    ///   0 1 2
    ///   3 4 5
    /// Solution 0 1 2 5 4 3, numbers: 0 -> 1, 3 -> 2.
    private func small(walls: [Edge] = []) -> Puzzle {
        Puzzle(id: "t", tier: .intro, rows: 2, cols: 3, numbers: [0: 1, 3: 2], walls: Set(walls),
               solution: [0, 1, 2, 5, 4, 3], effort: 0)
    }

    func testStartsOnOne() {
        let board = PathBoard(puzzle: small())
        XCTAssertEqual(board.path, [0])
        XCTAssertEqual(board.reachedNumber, 1)
        XCTAssertFalse(board.isSolved)
    }

    func testSolvesAlongSolution() {
        var board = PathBoard(puzzle: small())
        XCTAssertEqual(board.move(to: 1), .extended)
        XCTAssertEqual(board.move(to: 2), .extended)
        XCTAssertEqual(board.move(to: 5), .extended)
        XCTAssertEqual(board.move(to: 4), .extended)
        XCTAssertEqual(board.move(to: 3), .solved)
        XCTAssertTrue(board.isSolved)
    }

    func testCannotFinishEarly() {
        var board = PathBoard(puzzle: small())
        XCTAssertEqual(board.move(to: 3), .blocked)
        XCTAssertEqual(board.path, [0])
    }

    func testNonAdjacentIsIgnored() {
        var board = PathBoard(puzzle: small())
        XCTAssertEqual(board.move(to: 2), .ignored)
        XCTAssertEqual(board.move(to: 4), .ignored)
    }

    func testWallBlocksStep() {
        var board = PathBoard(puzzle: small(walls: [Edge(0, 1)]))
        XCTAssertEqual(board.move(to: 1), .ignored)
    }

    func testNumbersMustComeInOrder() {
        let puzzle = Puzzle(id: "o", tier: .intro, rows: 1, cols: 4, numbers: [0: 1, 1: 3, 2: 2, 3: 4],
                            walls: [], solution: [0, 1, 2, 3], effort: 0)
        var board = PathBoard(puzzle: puzzle)
        XCTAssertEqual(board.move(to: 1), .blocked)
    }

    func testReachedNumberSignal() {
        let puzzle = Puzzle(id: "r", tier: .intro, rows: 1, cols: 3, numbers: [0: 1, 1: 2, 2: 3],
                            walls: [], solution: [0, 1, 2], effort: 0)
        var board = PathBoard(puzzle: puzzle)
        XCTAssertEqual(board.move(to: 1), .reachedNumber(2))
        XCTAssertEqual(board.reachedNumber, 2)
        XCTAssertEqual(board.move(to: 2), .solved)
    }

    func testMovingBackCutsTheLine() {
        var board = PathBoard(puzzle: small())
        board.move(to: 1)
        board.move(to: 2)
        board.move(to: 5)
        XCTAssertEqual(board.move(to: 1), .retracted)
        XCTAssertEqual(board.path, [0, 1])
        XCTAssertFalse(board.contains(2))
        XCTAssertFalse(board.contains(5))
    }

    func testUndoAndReset() {
        var board = PathBoard(puzzle: small())
        board.move(to: 1)
        board.move(to: 2)
        board.undo()
        XCTAssertEqual(board.path, [0, 1])
        board.reset()
        XCTAssertEqual(board.path, [0])
        board.undo()
        XCTAssertEqual(board.path, [0], "the start cell is never removed")
    }

    func testHintCutsWrongPartAndExtends() {
        var board = PathBoard(puzzle: small())
        board.move(to: 1)
        board.move(to: 4)          // wrong: the solution goes 1 -> 2
        XCTAssertEqual(board.correctPrefix, 2)
        let added = board.applyHint(steps: 2)
        XCTAssertEqual(added, [2, 5])
        XCTAssertEqual(board.path, [0, 1, 2, 5])
    }

    func testHintCanFinish() {
        var board = PathBoard(puzzle: small())
        board.applyHint(steps: 99)
        XCTAssertTrue(board.isSolved)
    }
}

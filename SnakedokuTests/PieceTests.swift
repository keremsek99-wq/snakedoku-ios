import XCTest
@testable import Snakedoku

/// 1.4 sewing-box pieces on the board rules.
final class PieceTests: XCTestCase {
    /// 2x3 grid      0 1 2
    ///               3 4 5
    private func grid(numbers: [Int: Int], solution: [Int], rows: Int = 2, cols: Int = 3) -> Puzzle {
        Puzzle(id: "p", tier: .intro, rows: rows, cols: cols, numbers: numbers, walls: [],
               solution: solution, effort: 0)
    }

    /// A thimble closes its hole: the line never enters it and it does not count.
    func testThimbleIsNeverEntered() {
        var puzzle = grid(numbers: [3: 1, 5: 2], solution: [3, 0, 1, 4, 5])
        puzzle.thimbles = [2]
        XCTAssertEqual(puzzle.openCount, 5)
        var board = PathBoard(puzzle: puzzle)
        XCTAssertEqual(board.move(to: 0), .extended)
        XCTAssertEqual(board.move(to: 1), .extended)
        XCTAssertNotEqual(board.move(to: 2), .extended)
        XCTAssertEqual(board.path, [3, 0, 1])
        XCTAssertEqual(board.move(to: 4), .extended)
        XCTAssertEqual(board.move(to: 5), .solved)
    }

    /// A ribbon sends the line out in its direction only.
    func testRibbonPointsTheWay() {
        var puzzle = grid(numbers: [0: 1, 3: 2], solution: [0, 1, 2, 5, 4, 3])
        puzzle.ribbons = [1: .right]
        var board = PathBoard(puzzle: puzzle)
        XCTAssertEqual(board.move(to: 1), .extended)
        XCTAssertNotEqual(board.move(to: 4), .extended)
        XCTAssertEqual(board.path, [0, 1])
        XCTAssertEqual(board.move(to: 2), .extended)
    }

    /// A two-hole button: the line goes straight through, no turn.
    func testButtonKeepsTheLineStraight() {
        // 3x3 snake 0 1 2 / 5 4 3 / 6 7 8, the button on 4 (entered from 5, left to 3).
        var puzzle = grid(numbers: [0: 1, 8: 2], solution: [0, 1, 2, 5, 4, 3, 6, 7, 8], rows: 3, cols: 3)
        puzzle.straights = [4]
        var board = PathBoard(puzzle: puzzle)
        for cell in [1, 2, 5, 4] { XCTAssertEqual(board.move(to: cell), .extended) }
        XCTAssertNotEqual(board.move(to: 7), .extended)
        XCTAssertEqual(board.head, 4)
        XCTAssertEqual(board.move(to: 3), .extended)
    }

    /// Into one needle hole, out of its partner: the pair is one step of the line.
    func testTunnelPullsTheLineThrough() {
        var puzzle = grid(numbers: [3: 1, 4: 2], solution: [3, 0, 5, 2, 1, 4])
        puzzle.tunnels = [0: 5, 5: 0]
        XCTAssertTrue(puzzle.pieces.contains(.tunnel))
        var board = PathBoard(puzzle: puzzle)
        XCTAssertEqual(board.move(to: 0), .extended)
        XCTAssertEqual(board.path, [3, 0, 5])
        XCTAssertEqual(board.move(to: 2), .extended)
        XCTAssertEqual(board.move(to: 1), .extended)
        XCTAssertEqual(board.move(to: 4), .solved)
    }

    /// A saved line that no longer fits its level (the level's board changed in 1.4)
    /// keeps only the part that is still legal.
    func testRestoreDropsIllegalSteps() {
        var puzzle = grid(numbers: [3: 1, 5: 2], solution: [3, 0, 1, 4, 5])
        puzzle.thimbles = [2]
        var board = PathBoard(puzzle: puzzle)
        board.restore([3, 0, 1, 2, 5])
        XCTAssertEqual(board.path, [3, 0, 1])
    }

    func testBossLevelsPayNeedles() {
        XCTAssertEqual(LevelKind.hard.bonusNeedles, 1)
        XCTAssertEqual(LevelKind.veryhard.bonusNeedles, 2)
        XCTAssertEqual(LevelKind.breather.bonusNeedles, 0)
        XCTAssertTrue(LevelKind.veryhard.isBoss)
        XCTAssertFalse(LevelKind.teach.isBoss)
    }

    /// The teaching hand pops from one needle hole to the other instead of sliding across.
    @MainActor
    func testHandHopsOverNeedleHoles() {
        let points = [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 5, y: 5), CGPoint(x: 6, y: 5)]
        XCTAssertEqual(TutorialHand.point(along: points, at: 0.5, jumps: [2]), CGPoint(x: 1, y: 0))
        XCTAssertEqual(TutorialHand.point(along: points, at: 0.75, jumps: [2]), CGPoint(x: 5.5, y: 5))
    }

    /// Analytics reads level types from one label.
    func testKindLabel() {
        var puzzle = grid(numbers: [3: 1, 5: 2], solution: [3, 0, 1, 4, 5])
        XCTAssertEqual(puzzle.kindLabel, "regular")
        puzzle.kind = .teach
        puzzle.piece = .thimble
        XCTAssertEqual(puzzle.kindLabel, "teach-thimble")
        puzzle.kind = .hard
        XCTAssertEqual(puzzle.kindLabel, "hard")
    }
}

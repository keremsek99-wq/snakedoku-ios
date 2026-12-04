import Foundation

/// The player's line on one puzzle. Pure logic: no UI, fully unit tested.
struct PathBoard {
    enum Step: Equatable {
        case extended
        case reachedNumber(Int)
        case retracted
        case solved
        case ignored
        case blocked
    }

    let puzzle: Puzzle
    private(set) var path: [Int]
    private var onPath: [Bool]

    init(puzzle: Puzzle) {
        self.puzzle = puzzle
        path = [puzzle.startCell]
        onPath = Array(repeating: false, count: puzzle.cellCount)
        onPath[puzzle.startCell] = true
    }

    var head: Int { path[path.count - 1] }

    /// Highest number already on the line (1 at the start).
    var reachedNumber: Int {
        var best = 0
        for cell in path {
            if let k = puzzle.numbers[cell], k > best { best = k }
        }
        return best
    }

    var isSolved: Bool {
        path.count == puzzle.cellCount && head == puzzle.endCell
    }

    var filledFraction: Double {
        Double(path.count) / Double(puzzle.cellCount)
    }

    func contains(_ cell: Int) -> Bool {
        cell >= 0 && cell < onPath.count && onPath[cell]
    }

    func index(of cell: Int) -> Int? {
        path.firstIndex(of: cell)
    }

    /// Try to move the head onto `cell` (one drag step).
    /// Moving back onto the line cuts it back to that cell.
    @discardableResult
    mutating func move(to cell: Int) -> Step {
        guard cell >= 0, cell < puzzle.cellCount, cell != head else { return .ignored }
        if onPath[cell] {
            guard let i = index(of: cell) else { return .ignored }
            truncate(keeping: i + 1)
            return .retracted
        }
        guard !isSolved else { return .ignored }
        guard puzzle.canStep(from: head, to: cell) else { return .ignored }
        if let k = puzzle.numbers[cell], k != reachedNumber + 1 {
            return .blocked
        }
        if cell == puzzle.endCell && path.count + 1 != puzzle.cellCount {
            return .blocked
        }
        path.append(cell)
        onPath[cell] = true
        if isSolved { return .solved }
        if let k = puzzle.numbers[cell] { return .reachedNumber(k) }
        return .extended
    }

    /// Keep the first `count` cells (at least the start cell).
    mutating func truncate(keeping count: Int) {
        let keep = max(1, min(count, path.count))
        while path.count > keep {
            let removed = path.removeLast()
            onPath[removed] = false
        }
    }

    mutating func undo() {
        truncate(keeping: path.count - 1)
    }

    mutating func reset() {
        truncate(keeping: 1)
    }

    /// Length of the line that still agrees with the unique solution.
    var correctPrefix: Int {
        var i = 0
        while i < path.count && i < puzzle.solution.count && path[i] == puzzle.solution[i] {
            i += 1
        }
        return i
    }

    /// Hint: cut back to the correct part of the line and extend it by `steps` cells.
    /// Returns the cells added.
    @discardableResult
    mutating func applyHint(steps: Int) -> [Int] {
        truncate(keeping: correctPrefix)
        var added: [Int] = []
        while added.count < steps && path.count < puzzle.solution.count {
            let next = puzzle.solution[path.count]
            path.append(next)
            onPath[next] = true
            added.append(next)
        }
        return added
    }
}

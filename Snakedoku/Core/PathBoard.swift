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
        path.count == puzzle.openCount && head == puzzle.endCell
    }

    var filledFraction: Double {
        Double(path.count) / Double(max(1, puzzle.openCount))
    }

    /// Where the head must go next, if a piece decides it (1.4): a ribbon points the
    /// way, a two-hole button keeps the line straight, a needle hole pulls it through
    /// to its partner. `nil`: free choice. `.some(nil)`: nowhere (the piece is blocked).
    var forcedNext: Int?? {
        let h = head
        let prev = path.count >= 2 ? path[path.count - 2] : nil
        if let partner = puzzle.tunnels[h], prev != partner {
            return .some(partner)
        }
        if let dir = puzzle.ribbons[h] {
            return .some(puzzle.cell(from: h, toward: dir))
        }
        if puzzle.straights.contains(h), let prev, puzzle.adjacent(prev, h) {
            let dr = puzzle.row(of: h) - puzzle.row(of: prev)
            let dc = puzzle.col(of: h) - puzzle.col(of: prev)
            let r = puzzle.row(of: h) + dr
            let c = puzzle.col(of: h) + dc
            return .some(puzzle.contains(row: r, col: c) ? puzzle.cell(row: r, col: c) : nil)
        }
        return nil
    }

    /// The pieces allow a step from the head to `cell`.
    private func piecesAllow(_ cell: Int) -> Bool {
        if case .some(let target) = forcedNext { return target == cell }
        // A needle hole's partner is reached only through the tunnel.
        return true
    }

    func contains(_ cell: Int) -> Bool {
        cell >= 0 && cell < onPath.count && onPath[cell]
    }

    func index(of cell: Int) -> Int? {
        path.firstIndex(of: cell)
    }

    /// True when the head may legally step onto `cell` right now.
    func canEnter(_ cell: Int) -> Bool {
        guard cell >= 0, cell < puzzle.cellCount, !onPath[cell], !isSolved else { return false }
        guard puzzle.canStep(from: head, to: cell), piecesAllow(cell) else { return false }
        if let k = puzzle.numbers[cell], k != reachedNumber + 1 { return false }
        if cell == puzzle.endCell && path.count + 1 != puzzle.openCount { return false }
        return true
    }

    /// The yarn is stuck: not finished and no legal cell next to the head.
    var isTangled: Bool {
        guard !isSolved else { return false }
        var options = puzzle.neighbours(of: head)
        if let partner = puzzle.tunnels[head] { options.append(partner) }
        return !options.contains(where: { canEnter($0) })
    }

    /// Index in `path` of the last numbered cell before the head (the head itself excluded).
    var lastButtonBeforeHead: Int {
        var i = path.count - 2
        while i > 0 {
            if puzzle.numbers[path[i]] != nil { return i }
            i -= 1
        }
        return 0
    }

    /// After a tangle: wind the yarn back to the last button it passed.
    /// Returns how many cells were removed.
    @discardableResult
    mutating func rewindToLastButton() -> Int {
        let before = path.count
        truncate(keeping: lastButtonBeforeHead + 1)
        return before - path.count
    }

    /// Replays a saved line through the rules. Stops at the first illegal step.
    mutating func restore(_ saved: [Int]) {
        reset()
        guard saved.first == puzzle.startCell else { return }
        for cell in saved.dropFirst() {
            // A needle hole already pulled the line through to this cell.
            if cell == head { continue }
            let step = move(to: cell)
            if step == .ignored || step == .blocked || step == .retracted { break }
        }
    }

    /// A line that follows the solution for a while, then wanders into a dead end.
    /// Used for screenshots and tests.
    static func demoTangle(for puzzle: Puzzle, minimumLength: Int = 10) -> PathBoard? {
        guard puzzle.solution.count > 4 else { return nil }
        for prefix in stride(from: 3, to: puzzle.solution.count - 2, by: 1) {
            var board = PathBoard(puzzle: puzzle)
            for cell in puzzle.solution[1..<prefix] { board.move(to: cell) }
            var guardSteps = 0
            while !board.isTangled && !board.isSolved && guardSteps < puzzle.cellCount {
                guardSteps += 1
                let options = puzzle.neighbours(of: board.head).filter { board.canEnter($0) }
                let onSolution = board.path.count < puzzle.solution.count ? puzzle.solution[board.path.count] : -1
                guard let next = options.first(where: { $0 != onSolution }) ?? options.first else { break }
                board.move(to: next)
            }
            if board.isTangled && board.path.count >= minimumLength { return board }
        }
        return nil
    }

    /// Try to move the head onto `cell` (one drag step).
    /// Moving back onto the line cuts it back to that cell.
    @discardableResult
    mutating func move(to cell: Int) -> Step {
        guard cell >= 0, cell < puzzle.cellCount, cell != head else { return .ignored }
        if onPath[cell] {
            guard let i = index(of: cell) else { return .ignored }
            truncate(keeping: i + 1)
            trimHalfTunnel()
            return .retracted
        }
        guard !isSolved else { return .ignored }
        guard puzzle.canStep(from: head, to: cell) else { return .ignored }
        guard piecesAllow(cell) else { return .blocked }
        if let k = puzzle.numbers[cell], k != reachedNumber + 1 {
            return .blocked
        }
        if cell == puzzle.endCell && path.count + 1 != puzzle.openCount {
            return .blocked
        }
        path.append(cell)
        onPath[cell] = true
        // Into a needle hole: the yarn comes straight out of its partner.
        if let partner = puzzle.tunnels[cell], !onPath[partner] {
            let fromPartner = path.count >= 2 && path[path.count - 2] == partner
            if !fromPartner && (partner != puzzle.endCell || path.count + 1 == puzzle.openCount)
                && puzzle.numbers[partner] == nil {
                path.append(partner)
                onPath[partner] = true
            }
        }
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
        trimHalfTunnel()
    }

    /// A line never stops inside a tunnel: if the head is a needle hole whose partner
    /// is not right behind it, that hole goes too.
    private mutating func trimHalfTunnel() {
        guard path.count >= 2, let partner = puzzle.tunnels[head], path[path.count - 2] != partner else { return }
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
        // A hint never leaves the yarn halfway through a tunnel.
        if let partner = puzzle.tunnels[head], !onPath[partner], path.count < puzzle.solution.count,
           puzzle.solution[path.count] == partner {
            path.append(partner)
            onPath[partner] = true
            added.append(partner)
        }
        return added
    }
}

import Foundation

enum Tier: String, Codable, CaseIterable {
    case intro, easy, medium, hard

    var label: String {
        switch self {
        case .intro: return String(localized: "Warm-up")
        case .easy: return String(localized: "Easy")
        case .medium: return String(localized: "Medium")
        case .hard: return String(localized: "Hard")
        }
    }
}

/// An undirected edge between two orthogonally adjacent cells, stored low-high.
struct Edge: Hashable {
    let a: Int
    let b: Int

    init(_ x: Int, _ y: Int) {
        a = min(x, y)
        b = max(x, y)
    }
}

/// One path puzzle: draw a single line from 1 to the last number, through the
/// numbers in order, filling every cell. Walls block the line between two cells.
struct Puzzle: Identifiable, Hashable {
    let id: String
    let tier: Tier
    let rows: Int
    let cols: Int
    /// cell index -> number (1...lastNumber)
    let numbers: [Int: Int]
    let walls: Set<Edge>
    /// The unique solution, cell by cell, starting at number 1.
    let solution: [Int]
    /// Solver effort for the uniqueness proof; a rough difficulty signal.
    let effort: Int

    var cellCount: Int { rows * cols }
    var lastNumber: Int { numbers.values.max() ?? 0 }

    var startCell: Int {
        numbers.first(where: { $0.value == 1 })?.key ?? 0
    }

    var endCell: Int {
        let last = lastNumber
        return numbers.first(where: { $0.value == last })?.key ?? 0
    }

    func row(of cell: Int) -> Int { cell / cols }
    func col(of cell: Int) -> Int { cell % cols }
    func cell(row: Int, col: Int) -> Int { row * cols + col }

    func contains(row: Int, col: Int) -> Bool {
        row >= 0 && row < rows && col >= 0 && col < cols
    }

    /// Orthogonal neighbours inside the board, walls ignored.
    func neighbours(of cell: Int) -> [Int] {
        let r = row(of: cell)
        let c = col(of: cell)
        var out: [Int] = []
        if r > 0 { out.append(cell - cols) }
        if r < rows - 1 { out.append(cell + cols) }
        if c > 0 { out.append(cell - 1) }
        if c < cols - 1 { out.append(cell + 1) }
        return out
    }

    /// Orthogonal neighbours with no wall in between.
    func canStep(from a: Int, to b: Int) -> Bool {
        guard a >= 0, b >= 0, a < cellCount, b < cellCount, a != b else { return false }
        let dr = abs(row(of: a) - row(of: b))
        let dc = abs(col(of: a) - col(of: b))
        guard dr + dc == 1 else { return false }
        return !walls.contains(Edge(a, b))
    }
}

/// The JSON shape written by pipeline/build_packs.py.
struct PuzzleRecord: Decodable {
    let n: Int?
    let date: String?
    let tier: String
    let r: Int
    let c: Int
    let clues: [[Int]]
    let walls: [[Int]]
    let sol: [Int]
    let nodes: Int

    func puzzle() -> Puzzle? {
        guard let tier = Tier(rawValue: tier) else { return nil }
        var numbers: [Int: Int] = [:]
        for pair in clues where pair.count == 2 {
            numbers[pair[0]] = pair[1]
        }
        var edges = Set<Edge>()
        for pair in walls where pair.count == 2 {
            edges.insert(Edge(pair[0], pair[1]))
        }
        let id: String
        if let date {
            id = "D-\(date)"
        } else {
            id = "L-\(n ?? 0)"
        }
        return Puzzle(id: id, tier: tier, rows: r, cols: c, numbers: numbers, walls: edges,
                      solution: sol, effort: nodes)
    }
}

struct LevelPackFile: Decodable {
    let version: Int
    let levels: [PuzzleRecord]
}

struct DailyPackFile: Decodable {
    let version: Int
    let days: [PuzzleRecord]
}

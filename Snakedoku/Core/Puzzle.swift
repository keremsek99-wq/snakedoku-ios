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

/// What a level is in the 1.4 rhythm.
enum LevelKind: String, Codable {
    case regular, hard, veryhard, breather, teach, piece

    /// Every 10th level is a hard patch, every 30th a very hard one: both pay out.
    var isBoss: Bool { self == .hard || self == .veryhard }
    var bonusNeedles: Int {
        switch self {
        case .hard: return 1
        case .veryhard: return 2
        default: return 0
        }
    }
}

/// The sewing-box pieces a board can carry (1.4).
enum SewingPiece: String, Codable, CaseIterable {
    /// A closed hole: the line never enters it.
    case thimble
    /// A one-way hole: the line leaves it in the ribbon's direction.
    case ribbon
    /// A two-hole button: the line goes straight through, no turn.
    case button
    /// Two needle holes: entering one, the line comes out of the other.
    case tunnel
}

enum Direction: String, Codable, Hashable {
    case up, right, down, left

    var delta: (row: Int, col: Int) {
        switch self {
        case .up: return (-1, 0)
        case .right: return (0, 1)
        case .down: return (1, 0)
        case .left: return (0, -1)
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
    /// 1.4: closed holes (thimbles), one-way holes (ribbons), two-hole buttons
    /// (straight through) and needle-hole tunnels (cell -> partner, both ways).
    var thimbles: Set<Int> = []
    var ribbons: [Int: Direction] = [:]
    var straights: Set<Int> = []
    var tunnels: [Int: Int] = [:]
    var kind: LevelKind = .regular
    /// The piece a teaching level shows (its first 3 levels in a chapter).
    var piece: SewingPiece? = nil

    /// Level type for analytics: "regular", "hard", "veryhard", "breather",
    /// or "teach-<piece>" / "piece-<piece>" on sewing-box boards.
    var kindLabel: String {
        guard kind == .teach || kind == .piece, let piece else { return kind.rawValue }
        return "\(kind.rawValue)-\(piece.rawValue)"
    }

    var cellCount: Int { rows * cols }
    /// Holes the line has to fill (thimbles do not count).
    var openCount: Int { cellCount - thimbles.count }

    /// Pieces on this board, for the teaching hand and the level's label.
    var pieces: Set<SewingPiece> {
        var out = Set<SewingPiece>()
        if !thimbles.isEmpty { out.insert(.thimble) }
        if !ribbons.isEmpty { out.insert(.ribbon) }
        if !straights.isEmpty { out.insert(.button) }
        if !tunnels.isEmpty { out.insert(.tunnel) }
        return out
    }

    /// Two grid-adjacent holes (a tunnel step is not adjacent).
    func adjacent(_ a: Int, _ b: Int) -> Bool {
        abs(row(of: a) - row(of: b)) + abs(col(of: a) - col(of: b)) == 1
    }

    /// The hole one step from `cell` in `direction`, if it is on the board.
    func cell(from cell: Int, toward direction: Direction) -> Int? {
        let r = row(of: cell) + direction.delta.row
        let c = col(of: cell) + direction.delta.col
        return contains(row: r, col: c) ? self.cell(row: r, col: c) : nil
    }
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

    /// Orthogonal neighbours with no wall in between, or the two ends of a tunnel.
    /// Thimbles are never entered. Direction rules (ribbons, buttons, a tunnel's pull)
    /// live in `PathBoard`, which knows where the line came from.
    func canStep(from a: Int, to b: Int) -> Bool {
        guard a >= 0, b >= 0, a < cellCount, b < cellCount, a != b else { return false }
        guard !thimbles.contains(a), !thimbles.contains(b) else { return false }
        if tunnels[a] == b { return true }
        guard adjacent(a, b) else { return false }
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
    // 1.4 fields, absent in older packs and on most levels.
    let kind: String?
    let piece: String?
    let thimbles: [Int]?
    let ribbons: [[String]]?
    let straights: [Int]?
    let tunnels: [[Int]]?

    enum CodingKeys: String, CodingKey {
        case n, date, tier, r, c, clues, walls, sol, nodes, kind, piece, thimbles, ribbons, straights, tunnels
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        n = try c.decodeIfPresent(Int.self, forKey: .n)
        date = try c.decodeIfPresent(String.self, forKey: .date)
        tier = try c.decode(String.self, forKey: .tier)
        r = try c.decode(Int.self, forKey: .r)
        self.c = try c.decode(Int.self, forKey: .c)
        clues = try c.decode([[Int]].self, forKey: .clues)
        walls = try c.decode([[Int]].self, forKey: .walls)
        sol = try c.decode([Int].self, forKey: .sol)
        nodes = try c.decode(Int.self, forKey: .nodes)
        kind = try c.decodeIfPresent(String.self, forKey: .kind)
        piece = try c.decodeIfPresent(String.self, forKey: .piece)
        thimbles = try c.decodeIfPresent([Int].self, forKey: .thimbles)
        straights = try c.decodeIfPresent([Int].self, forKey: .straights)
        tunnels = try c.decodeIfPresent([[Int]].self, forKey: .tunnels)
        // Ribbons are [cell, "direction"] pairs: mixed types, read as strings.
        if var list = try? c.nestedUnkeyedContainer(forKey: .ribbons) {
            var out: [[String]] = []
            while !list.isAtEnd {
                var pair = try list.nestedUnkeyedContainer()
                let cell = try pair.decode(Int.self)
                let dir = try pair.decode(String.self)
                out.append(["\(cell)", dir])
            }
            ribbons = out
        } else {
            ribbons = nil
        }
    }

    func puzzle() -> Puzzle? {
        // 1.4 boards carry their own tier names (teach_thimble, ribbon, veryhard, ...);
        // for the UI they read as the nearest classic tier.
        let tier = Tier(rawValue: tier) ?? (tier.hasPrefix("teach") ? .easy : tier == "veryhard" ? .hard : .medium)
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
        var puzzle = Puzzle(id: id, tier: tier, rows: r, cols: c, numbers: numbers, walls: edges,
                            solution: sol, effort: nodes)
        puzzle.thimbles = Set(thimbles ?? [])
        puzzle.straights = Set(straights ?? [])
        for pair in ribbons ?? [] where pair.count == 2 {
            if let cell = Int(pair[0]), let dir = Direction(rawValue: pair[1]) { puzzle.ribbons[cell] = dir }
        }
        for pair in tunnels ?? [] where pair.count == 2 {
            puzzle.tunnels[pair[0]] = pair[1]
            puzzle.tunnels[pair[1]] = pair[0]
        }
        puzzle.kind = kind.flatMap(LevelKind.init(rawValue:)) ?? .regular
        puzzle.piece = piece.flatMap(SewingPiece.init(rawValue:))
        return puzzle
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

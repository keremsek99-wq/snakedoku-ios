import SwiftUI

/// The fabric patch a solved puzzle leaves behind. The unique solution is cut into
/// runs between consecutive buttons; each run gets a fabric colour and a motif.
/// Everyone who solves the same puzzle gets the same patch and the same tune.
struct PatchDesign {
    enum Motif: Int, CaseIterable {
        case plain, stripes, dots, check
    }

    let id: String
    let rows: Int
    let cols: Int
    let solution: [Int]
    let buttons: [Int: Int]
    /// cell -> run index (0-based)
    let run: [Int]
    let runCount: Int
    let colors: [Color]
    /// Palette slot of each run's colour (for tests and stable comparisons).
    let colorSlots: [Int]
    let motifs: [Motif]

    init(puzzle: Puzzle, palette: [Color]) {
        id = puzzle.id
        rows = puzzle.rows
        cols = puzzle.cols
        solution = puzzle.solution
        buttons = puzzle.numbers
        let runs = PatchDesign.runs(for: puzzle)
        run = runs
        let count = max(1, (runs.max() ?? 0) + 1)
        runCount = count
        let seed = PatchDesign.stableHash(puzzle.id)
        let colorOffset = Int(seed % 997)
        let motifOffset = Int((seed / 997) % 13)
        let safePalette = palette.isEmpty ? [Color.gray] : palette
        // Step 1 keeps neighbouring runs in different colours and motifs.
        let slots = (0..<count).map { (colorOffset + $0) % safePalette.count }
        colorSlots = slots
        colors = slots.map { safePalette[$0] }
        motifs = (0..<count).map { Motif.allCases[(motifOffset + $0) % Motif.allCases.count] }
    }

    /// Run index for every cell. A button closes the run that reaches it;
    /// button 1 opens run 0.
    static func runs(for puzzle: Puzzle) -> [Int] {
        var out = Array(repeating: 0, count: puzzle.cellCount)
        var current = 0
        for (i, cell) in puzzle.solution.enumerated() where cell < out.count {
            out[cell] = current
            if i > 0, i < puzzle.solution.count - 1, puzzle.numbers[cell] != nil {
                current += 1
            }
        }
        return out
    }

    /// Five-note scale over two octaves, as MIDI notes from C4.
    static let scale = [60, 62, 64, 67, 69, 72, 74, 76, 79, 81]

    /// One note per button, in order. A gentle walk over the pentatonic scale
    /// driven by the length of each run; the last button resolves home.
    static func melody(for puzzle: Puzzle) -> [Int] {
        let indices = buttonIndices(for: puzzle)
        guard !indices.isEmpty else { return [] }
        var notes: [Int] = []
        var step = 4
        for (k, index) in indices.enumerated() {
            if k == indices.count - 1 && k > 0 {
                notes.append(72)
                break
            }
            notes.append(scale[step])
            let nextIndex = k + 1 < indices.count ? indices[k + 1] : index
            let runLength = max(0, nextIndex - index)
            var move = runLength % 5 - 2
            if move == 0 { move = (k % 2 == 0) ? 1 : -1 }
            // Bounce off the ends of the scale instead of sticking to them.
            var target = step + move
            if target > scale.count - 1 { target = step - abs(move) }
            if target < 0 { target = step + abs(move) }
            step = min(scale.count - 1, max(0, target))
        }
        return notes
    }

    /// Position in the solution of each button, ordered by number.
    static func buttonIndices(for puzzle: Puzzle) -> [Int] {
        var pairs: [(Int, Int)] = []
        for (i, cell) in puzzle.solution.enumerated() {
            if let k = puzzle.numbers[cell] { pairs.append((k, i)) }
        }
        return pairs.sorted { $0.0 < $1.0 }.map { $0.1 }
    }

    /// FNV-1a; Swift's own hashValue changes between launches.
    static func stableHash(_ text: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return hash
    }

    // MARK: - Cache for quilts

    private static var cache: [String: PatchDesign] = [:]

    static func forLevel(_ level: Int) -> PatchDesign? {
        guard let puzzle = PackStore.shared.level(level) else { return nil }
        let key = "\(level)"
        if let hit = cache[key] { return hit }
        let design = PatchDesign(puzzle: puzzle, palette: Chapter(level: level).palette)
        cache[key] = design
        return design
    }

    static func forDaily(_ puzzle: Puzzle) -> PatchDesign {
        let key = puzzle.id
        if let hit = cache[key] { return hit }
        // Daily patches take the colours of the chapter matching the puzzle's month.
        let parts = puzzle.id.split(separator: "-")
        let month = parts.count >= 3 ? (Int(parts[2]) ?? 1) : 1
        let design = PatchDesign(puzzle: puzzle, palette: Chapter(number: month).palette)
        cache[key] = design
        return design
    }
}

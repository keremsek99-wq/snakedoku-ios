import SwiftUI

enum Session: Hashable {
    case daily(key: String)
    case levels
}

struct GameView: View {
    let session: Session
    var autoSolve = false

    @EnvironmentObject private var progress: ProgressStore
    @Environment(\.dismiss) private var dismiss

    @State private var levelNumber: Int
    @State private var board: PathBoard
    @State private var startedAt = Date()
    @State private var finalSeconds: Int? = nil
    @State private var hints = 0
    @State private var replay: Double = 1
    @State private var hintCells: Set<Int> = []
    @State private var flashCell: Int? = nil
    @State private var tracking = false
    @State private var showWin = false

    init(session: Session, startLevel: Int = 1, autoSolve: Bool = false) {
        self.session = session
        self.autoSolve = autoSolve
        let puzzle: Puzzle
        switch session {
        case .daily(let key):
            puzzle = PackStore.shared.dailies[key] ?? PackStore.shared.daily(for: Date()) ?? PackStore.shared.levels[0]
        case .levels:
            puzzle = PackStore.shared.level(startLevel) ?? PackStore.shared.levels[0]
        }
        _levelNumber = State(initialValue: startLevel)
        _board = State(initialValue: PathBoard(puzzle: puzzle))
    }

    private var puzzle: Puzzle { board.puzzle }
    private var solved: Bool { finalSeconds != nil }

    private var title: String {
        switch session {
        case .daily: return "Daily"
        case .levels: return "Level \(levelNumber)"
        }
    }

    var body: some View {
        VStack(spacing: 18) {
            header
            BoardView(puzzle: puzzle, path: board.path, replay: replay, hintCells: hintCells,
                      flashCell: flashCell,
                      onTouch: { cell, first in touch(cell, first: first) },
                      onRelease: { tracking = false })
                .padding(.horizontal, 16)
            controls
            Spacer(minLength: 0)
        }
        .padding(.top, 8)
        .background(Theme.paper.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showWin) {
            WinView(session: session, levelNumber: levelNumber, seconds: finalSeconds ?? 0, hints: hints,
                    tier: puzzle.tier, dateKey: dateKey,
                    onNext: nextLevel, onHome: { showWin = false; dismiss() })
                .environmentObject(progress)
                .presentationDetents([.medium])
                .interactiveDismissDisabled()
        }
        .onAppear {
            if autoSolve { solveForScreenshot() }
        }
    }

    private var dateKey: String? {
        if case .daily(let key) = session { return key }
        return nil
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(puzzle.tier.label.uppercased())
                    .font(.caption.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(Theme.quiet)
                Text("Connect 1 to \(puzzle.lastNumber). Fill every cell.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.ink)
            }
            Spacer()
            TimelineView(.periodic(from: startedAt, by: 1)) { context in
                Text(clock(finalSeconds ?? Int(context.date.timeIntervalSince(startedAt))))
                    .font(.system(.title3, design: .rounded).monospacedDigit().weight(.semibold))
                    .foregroundStyle(Theme.ink)
            }
        }
        .padding(.horizontal, 20)
    }

    private var controls: some View {
        HStack(spacing: 12) {
            ControlButton(symbol: "arrow.uturn.backward", label: "Undo") {
                board.undo()
                hintCells = []
            }
            .disabled(solved || board.path.count <= 1)
            ControlButton(symbol: "arrow.counterclockwise", label: "Reset") {
                board.reset()
                hintCells = []
            }
            .disabled(solved || board.path.count <= 1)
            ControlButton(symbol: "lightbulb", label: "Hint", tint: Theme.hint) {
                hint()
            }
            .disabled(solved)
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Input

    private func touch(_ cell: Int, first: Bool) {
        guard !solved else { return }
        if first {
            // A new touch starts on the line (cuts back to it) or right next to the head.
            if board.contains(cell) {
                tracking = true
            } else if puzzle.canStep(from: board.head, to: cell) {
                tracking = true
            } else {
                tracking = false
                return
            }
        }
        guard tracking else { return }
        follow(to: cell)
    }

    /// Walks the head toward the finger one cell at a time, so fast drags don't skip cells.
    private func follow(to target: Int) {
        var guardSteps = 0
        while board.head != target && guardSteps < 16 && !solved {
            guardSteps += 1
            let next: Int
            if board.contains(target) {
                next = target
            } else {
                let hr = puzzle.row(of: board.head)
                let hc = puzzle.col(of: board.head)
                let dr = puzzle.row(of: target) - hr
                let dc = puzzle.col(of: target) - hc
                let vertical = puzzle.cell(row: hr + (dr > 0 ? 1 : -1), col: hc)
                let horizontal = puzzle.cell(row: hr, col: hc + (dc > 0 ? 1 : -1))
                if abs(dr) >= abs(dc), dr != 0 {
                    next = (puzzle.canStep(from: board.head, to: vertical) || dc == 0) ? vertical : horizontal
                } else if dc != 0 {
                    next = (puzzle.canStep(from: board.head, to: horizontal) || dr == 0) ? horizontal : vertical
                } else {
                    break
                }
            }
            let step = board.move(to: next)
            if !react(to: step, cell: next) { break }
        }
    }

    /// Returns true when the head moved and following may continue.
    private func react(to step: PathBoard.Step, cell: Int) -> Bool {
        switch step {
        case .extended:
            hintCells.remove(cell)
            Haptics.step()
            return true
        case .reachedNumber:
            hintCells.remove(cell)
            Haptics.number()
            return true
        case .retracted:
            return true
        case .solved:
            finish()
            return false
        case .blocked:
            Haptics.blocked()
            flash(cell)
            return false
        case .ignored:
            return false
        }
    }

    private func flash(_ cell: Int) {
        guard puzzle.numbers[cell] != nil else { return }
        flashCell = cell
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            if flashCell == cell { flashCell = nil }
        }
    }

    private func hint() {
        guard !solved else { return }
        hints += 1
        let added = board.applyHint(steps: 3)
        hintCells = Set(added)
        Haptics.number()
        if board.isSolved { finish() }
    }

    // MARK: - Finish

    private func finish() {
        guard finalSeconds == nil else { return }
        let seconds = max(1, Int(Date().timeIntervalSince(startedAt)))
        finalSeconds = seconds
        hintCells = []
        Haptics.solved()
        switch session {
        case .daily(let key):
            progress.recordDaily(key: key, seconds: seconds, hints: hints)
        case .levels:
            progress.recordLevel(levelNumber, hints: hints)
        }
        // Replay: draw the finished snake from its tail to its head, then show the result.
        replay = 0
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            withAnimation(.easeInOut(duration: 1.3)) { replay = 1 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { showWin = true }
    }

    private func nextLevel() {
        showWin = false
        let next = levelNumber + 1
        guard let puzzle = PackStore.shared.level(next) else { return }
        levelNumber = next
        board = PathBoard(puzzle: puzzle)
        startedAt = Date()
        finalSeconds = nil
        hints = 0
        hintCells = []
        replay = 1
    }

    private func solveForScreenshot() {
        board.applyHint(steps: puzzle.cellCount)
        finish()
    }

    private func clock(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

struct ControlButton: View {
    let symbol: String
    let label: String
    var tint: Color = Theme.ink
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .semibold))
                Text(label)
                    .font(.caption.weight(.semibold))
            }
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

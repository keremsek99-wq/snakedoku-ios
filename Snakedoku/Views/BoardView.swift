import SwiftUI

/// Draws the grid, walls, numbers and the snake. Reports the cell under the finger.
struct BoardView: View, Animatable {
    let puzzle: Puzzle
    let path: [Int]
    /// 0...1 share of the line drawn; animated for the end-of-level replay.
    var replay: Double = 1
    var hintCells: Set<Int> = []
    var flashCell: Int? = nil
    var onTouch: (Int, Bool) -> Void = { _, _ in }
    var onRelease: () -> Void = {}

    var animatableData: Double {
        get { replay }
        set { replay = newValue }
    }

    @State var touching = false

    var body: some View {
        GeometryReader { geo in
            let unit = min(geo.size.width / CGFloat(puzzle.cols), geo.size.height / CGFloat(puzzle.rows))
            let width = unit * CGFloat(puzzle.cols)
            let height = unit * CGFloat(puzzle.rows)
            Canvas { context, _ in
                BoardPainter(puzzle: puzzle, path: path, replay: replay, hintCells: hintCells,
                             flashCell: flashCell, unit: unit).paint(&context)
            }
            .frame(width: width, height: height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let col = Int(floor(value.location.x / unit))
                        let row = Int(floor(value.location.y / unit))
                        guard puzzle.contains(row: row, col: col) else { return }
                        let first = !touching
                        touching = true
                        onTouch(puzzle.cell(row: row, col: col), first)
                    }
                    .onEnded { _ in
                        touching = false
                        onRelease()
                    }
            )
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(CGFloat(puzzle.cols) / CGFloat(puzzle.rows), contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel("Puzzle board, \(puzzle.rows) by \(puzzle.cols)")
    }
}

struct BoardPainter {
    let puzzle: Puzzle
    let path: [Int]
    let replay: Double
    let hintCells: Set<Int>
    let flashCell: Int?
    let unit: CGFloat

    func center(_ cell: Int) -> CGPoint {
        CGPoint(x: (CGFloat(puzzle.col(of: cell)) + 0.5) * unit,
                y: (CGFloat(puzzle.row(of: cell)) + 0.5) * unit)
    }

    func paint(_ context: inout GraphicsContext) {
        let full = CGRect(x: 0, y: 0, width: unit * CGFloat(puzzle.cols), height: unit * CGFloat(puzzle.rows))
        context.fill(Path(roundedRect: full, cornerRadius: unit * 0.22), with: .color(Theme.board))

        // grid
        var grid = Path()
        for c in 1..<puzzle.cols {
            let x = CGFloat(c) * unit
            grid.move(to: CGPoint(x: x, y: unit * 0.12))
            grid.addLine(to: CGPoint(x: x, y: full.height - unit * 0.12))
        }
        for r in 1..<puzzle.rows {
            let y = CGFloat(r) * unit
            grid.move(to: CGPoint(x: unit * 0.12, y: y))
            grid.addLine(to: CGPoint(x: full.width - unit * 0.12, y: y))
        }
        context.stroke(grid, with: .color(Theme.grid), lineWidth: 1)

        // hint glow
        for cell in hintCells {
            let rect = CGRect(x: CGFloat(puzzle.col(of: cell)) * unit, y: CGFloat(puzzle.row(of: cell)) * unit,
                              width: unit, height: unit).insetBy(dx: unit * 0.1, dy: unit * 0.1)
            context.fill(Path(roundedRect: rect, cornerRadius: unit * 0.2), with: .color(Theme.hint.opacity(0.28)))
        }

        // snake body
        let visible = max(1, Int((Double(path.count) * replay).rounded()))
        let body = Array(path.prefix(visible))
        if body.count > 1 {
            var line = Path()
            line.move(to: center(body[0]))
            for cell in body.dropFirst() {
                line.addLine(to: center(cell))
            }
            let style = { (width: CGFloat) in StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }
            context.stroke(line, with: .color(Theme.snakeDark), style: style(unit * 0.66))
            context.stroke(line, with: .color(Theme.snake), style: style(unit * 0.52))
            context.stroke(line, with: .color(Theme.snakeBelly.opacity(0.55)), style: style(unit * 0.14))
        }

        // walls
        var walls = Path()
        for edge in puzzle.walls {
            let r = CGFloat(puzzle.row(of: edge.a))
            let c = CGFloat(puzzle.col(of: edge.a))
            if edge.b == edge.a + 1 {
                walls.move(to: CGPoint(x: (c + 1) * unit, y: r * unit))
                walls.addLine(to: CGPoint(x: (c + 1) * unit, y: (r + 1) * unit))
            } else {
                walls.move(to: CGPoint(x: c * unit, y: (r + 1) * unit))
                walls.addLine(to: CGPoint(x: (c + 1) * unit, y: (r + 1) * unit))
            }
        }
        context.stroke(walls, with: .color(Theme.wall), style: StrokeStyle(lineWidth: unit * 0.1, lineCap: .round))

        // numbers: fruit until eaten, dark badge once the snake has passed
        let eaten = Set(body)
        for (cell, number) in puzzle.numbers {
            let p = center(cell)
            let radius = unit * 0.3
            let rect = CGRect(x: p.x - radius, y: p.y - radius, width: radius * 2, height: radius * 2)
            let isEaten = eaten.contains(cell)
            let flash = flashCell == cell
            let fill: Color = flash ? Theme.hint : (isEaten ? Theme.snakeDark : Theme.fruit)
            context.fill(Path(ellipseIn: rect), with: .color(fill))
            if !isEaten {
                var leaf = Path()
                leaf.addEllipse(in: CGRect(x: p.x + radius * 0.15, y: p.y - radius * 1.25,
                                           width: radius * 0.55, height: radius * 0.38))
                context.fill(leaf, with: .color(Theme.snake))
            }
            let label = Text("\(number)")
                .font(.system(size: unit * 0.3, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
            context.draw(label, at: p)
        }

        // head
        let headCell = body[body.count - 1]
        let hp = center(headCell)
        let hr = unit * 0.36
        context.fill(Path(ellipseIn: CGRect(x: hp.x - hr, y: hp.y - hr, width: hr * 2, height: hr * 2)),
                     with: .color(Theme.snakeDark))
        let inner = hr * 0.84
        context.fill(Path(ellipseIn: CGRect(x: hp.x - inner, y: hp.y - inner, width: inner * 2, height: inner * 2)),
                     with: .color(Theme.snake))
        var dx: CGFloat = 1
        var dy: CGFloat = 0
        if body.count > 1 {
            let prev = center(body[body.count - 2])
            dx = (hp.x - prev.x) / unit
            dy = (hp.y - prev.y) / unit
        }
        for side in [-1.0, 1.0] {
            let s = CGFloat(side)
            let eye = CGPoint(x: hp.x + dx * hr * 0.35 - dy * hr * 0.45 * s,
                              y: hp.y + dy * hr * 0.35 + dx * hr * 0.45 * s)
            let er = unit * 0.085
            context.fill(Path(ellipseIn: CGRect(x: eye.x - er, y: eye.y - er, width: er * 2, height: er * 2)),
                         with: .color(.white))
            let pr = er * 0.55
            let pupil = CGPoint(x: eye.x + dx * er * 0.35, y: eye.y + dy * er * 0.35)
            context.fill(Path(ellipseIn: CGRect(x: pupil.x - pr, y: pupil.y - pr, width: pr * 2, height: pr * 2)),
                         with: .color(.black))
        }
    }
}

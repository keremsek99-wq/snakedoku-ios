import SwiftUI

/// The linen board: holes, seams, buttons and Purl's yarn. Reports the cell
/// under the finger. `reveal` (0...1) animates the finished line into fabric.
struct BoardView: View, Animatable {
    let puzzle: Puzzle
    let path: [Int]
    var reveal: Double = 0
    var design: PatchDesign? = nil
    var hintCells: Set<Int> = []
    var flashCell: Int? = nil
    var mood: PurlMood = .normal
    var onTouch: (Int, Bool) -> Void = { _, _ in }
    var onRelease: () -> Void = {}

    var animatableData: Double {
        get { reveal }
        set { reveal = newValue }
    }

    @State var touching = false

    var body: some View {
        GeometryReader { geo in
            let unit = min(geo.size.width / CGFloat(puzzle.cols), geo.size.height / CGFloat(puzzle.rows))
            let width = unit * CGFloat(puzzle.cols)
            let height = unit * CGFloat(puzzle.rows)
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    BoardPainter(puzzle: puzzle, path: path, reveal: reveal, design: design, hintCells: hintCells,
                                 flashCell: flashCell, mood: mood, unit: unit).paint(&context)
                }
                .frame(width: width, height: height)
                if path.count == 1 && reveal == 0 {
                    StartPulse(diameter: unit * 0.86)
                        .position(x: (CGFloat(puzzle.col(of: puzzle.startCell)) + 0.5) * unit,
                                  y: (CGFloat(puzzle.row(of: puzzle.startCell)) + 0.5) * unit)
                }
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
        .accessibilityLabel("Board, \(puzzle.rows) by \(puzzle.cols), \(path.count) of \(puzzle.cellCount) holes stitched")
    }
}

/// Ring that breathes around button 1 until the first stitch.
struct StartPulse: View {
    let diameter: CGFloat
    @State var on = false

    var body: some View {
        Circle()
            .stroke(Theme.yarn, lineWidth: 3)
            .frame(width: diameter, height: diameter)
            .scaleEffect(on ? 1.4 : 0.95)
            .opacity(on ? 0 : 0.9)
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.easeOut(duration: 1.3).repeatForever(autoreverses: false)) { on = true }
            }
    }
}

struct BoardPainter {
    let puzzle: Puzzle
    let path: [Int]
    let reveal: Double
    let design: PatchDesign?
    let hintCells: Set<Int>
    let flashCell: Int?
    let mood: PurlMood
    let unit: CGFloat

    func center(_ cell: Int) -> CGPoint {
        CGPoint(x: (CGFloat(puzzle.col(of: cell)) + 0.5) * unit,
                y: (CGFloat(puzzle.row(of: cell)) + 0.5) * unit)
    }

    func cellRect(_ cell: Int) -> CGRect {
        CGRect(x: CGFloat(puzzle.col(of: cell)) * unit, y: CGFloat(puzzle.row(of: cell)) * unit,
               width: unit, height: unit)
    }

    func paint(_ context: inout GraphicsContext) {
        let width = unit * CGFloat(puzzle.cols)
        let height = unit * CGFloat(puzzle.rows)
        let full = CGRect(x: 0, y: 0, width: width, height: height)
        let cloth = Path(roundedRect: full, cornerRadius: unit * 0.3, style: .continuous)
        context.fill(cloth, with: .color(Theme.linen))

        let onLine = Set(path)
        context.drawLayer { layer in
            layer.clip(to: cloth)

            // Linen weave.
            var weave = Path()
            var x: CGFloat = 2
            while x < width {
                weave.move(to: CGPoint(x: x, y: 0))
                weave.addLine(to: CGPoint(x: x, y: height))
                x += 4
            }
            var y: CGFloat = 2
            while y < height {
                weave.move(to: CGPoint(x: 0, y: y))
                weave.addLine(to: CGPoint(x: width, y: y))
                y += 4
            }
            layer.stroke(weave, with: .color(Theme.ink.opacity(0.035)), lineWidth: 1)

            // Faint hole grid.
            var grid = Path()
            let inset = unit * 0.16
            for c in 1..<max(1, puzzle.cols) {
                let gx = CGFloat(c) * unit
                grid.move(to: CGPoint(x: gx, y: inset))
                grid.addLine(to: CGPoint(x: gx, y: height - inset))
            }
            for r in 1..<max(1, puzzle.rows) {
                let gy = CGFloat(r) * unit
                grid.move(to: CGPoint(x: inset, y: gy))
                grid.addLine(to: CGPoint(x: width - inset, y: gy))
            }
            layer.stroke(grid, with: .color(Theme.grid), lineWidth: 1.5)

            // Fabric appears from tail to head once the patch is done.
            if reveal > 0, let design {
                let shown = Int((Double(path.count) * min(1, reveal)).rounded(.down))
                for cell in path.prefix(shown) where cell < design.run.count {
                    let run = design.run[cell]
                    PatchPainter.fabric(layer, rect: cellRect(cell).insetBy(dx: -0.3, dy: -0.3),
                                        color: design.colors[run], motif: design.motifs[run])
                }
            }
        }

        // Empty holes.
        var holes = Path()
        let hr = unit * 0.05
        for cell in 0..<puzzle.cellCount where !onLine.contains(cell) && puzzle.numbers[cell] == nil {
            let p = center(cell)
            holes.addEllipse(in: CGRect(x: p.x - hr, y: p.y - hr, width: hr * 2, height: hr * 2))
        }
        context.fill(holes, with: .color(Theme.hole))

        // Needle hint glow.
        for cell in hintCells {
            let rect = cellRect(cell).insetBy(dx: unit * 0.08, dy: unit * 0.08)
            context.fill(Path(roundedRect: rect, cornerRadius: unit * 0.2), with: .color(Theme.button.opacity(0.32)))
        }

        // Seams: the line may not cross them.
        var seams = Path()
        let e = unit * 0.08
        for edge in puzzle.walls {
            let r = CGFloat(puzzle.row(of: edge.a))
            let c = CGFloat(puzzle.col(of: edge.a))
            if edge.b == edge.a + 1 {
                seams.move(to: CGPoint(x: (c + 1) * unit, y: r * unit + e))
                seams.addLine(to: CGPoint(x: (c + 1) * unit, y: (r + 1) * unit - e))
            } else {
                seams.move(to: CGPoint(x: c * unit + e, y: (r + 1) * unit))
                seams.addLine(to: CGPoint(x: (c + 1) * unit - e, y: (r + 1) * unit))
            }
        }
        context.stroke(seams, with: .color(Theme.seam),
                       style: StrokeStyle(lineWidth: unit * 0.08, lineCap: .round, dash: [unit * 0.14, unit * 0.1]))

        // Purl's yarn.
        if path.count > 1 {
            var line = Path()
            line.move(to: center(path[0]))
            for cell in path.dropFirst() { line.addLine(to: center(cell)) }
            let fade = 1 - min(1, reveal) * 0.92
            context.stroke(line, with: .color(Theme.yarnDark.opacity(fade)),
                           style: StrokeStyle(lineWidth: unit * 0.56, lineCap: .round, lineJoin: .round))
            context.stroke(line, with: .color(Theme.yarn.opacity(fade)),
                           style: StrokeStyle(lineWidth: unit * 0.46, lineCap: .round, lineJoin: .round))
            context.stroke(line, with: .color(Theme.yarnLight.opacity(fade)),
                           style: StrokeStyle(lineWidth: unit * 0.12, lineCap: .round, lineJoin: .round,
                                              dash: [unit * 0.1, unit * 0.18]))
            if reveal > 0 {
                let stitched = line.trimmedPath(from: 0, to: CGFloat(min(1, reveal)))
                context.stroke(stitched, with: .color(Theme.thread),
                               style: StrokeStyle(lineWidth: unit * 0.07, lineCap: .round, lineJoin: .round,
                                                  dash: [unit * 0.18, unit * 0.12]))
            }
        }

        // Buttons: mustard until sewn, indigo once the yarn passes through.
        for (cell, number) in puzzle.numbers {
            let p = center(cell)
            let r = unit * 0.3
            let disc = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
            let sewn = onLine.contains(cell)
            var fill = sewn ? Theme.sewn : Theme.button
            var rim = sewn ? Theme.sewnDark : Theme.buttonDark
            var ink = sewn ? Color.white : Theme.buttonText
            if reveal > 0 {
                fill = Theme.thread
                rim = Theme.dash
                ink = Theme.buttonText
            }
            if flashCell == cell {
                fill = Theme.rose
                rim = Theme.yarnDark
                ink = .white
            }
            context.fill(disc, with: .color(fill))
            context.stroke(disc, with: .color(rim), lineWidth: unit * 0.04)
            let label = Text("\(number)")
                .font(.system(size: unit * 0.3, weight: .heavy, design: .rounded))
                .foregroundColor(ink)
            context.draw(label, at: p)
        }

        // Purl's head leads the line.
        if path.count > 1 {
            let head = path[path.count - 1]
            let a = center(path[path.count - 2])
            let b = center(head)
            let direction = CGVector(dx: (b.x - a.x) / unit, dy: (b.y - a.y) / unit)
            Art.purlHead(context, center: b, radius: unit * 0.38, direction: direction, mood: mood)
        }
    }
}

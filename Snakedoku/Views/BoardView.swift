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
    var yarn: Yarn = .terracotta
    /// Sewing box items worn on the board (1.2): Purl's needle and the button set.
    var needle: SewingItem? = nil
    var buttons: SewingItem? = nil
    /// Cells the tutorial hand traces before the first stitch (levels 1–3).
    var guide: [Int] = []
    /// Teaching levels (1.4): the hand's route through a piece, and the pieces that breathe.
    var pieceGuide: [Int] = []
    var piecePulse: [Int] = []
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
                TimelineView(.periodic(from: .now, by: 0.2)) { timeline in
                    let shownMood = BoardView.mood(mood, at: timeline.date, idle: reveal == 0 && path.count > 1)
                    Canvas { context, _ in
                        BoardPainter(puzzle: puzzle, path: path, reveal: reveal, design: design, hintCells: hintCells,
                                     flashCell: flashCell, mood: shownMood, yarn: yarn, needle: needle, buttons: buttons,
                                     unit: unit).paint(&context)
                    }
                }
                .frame(width: width, height: height)
                if reveal == 0 {
                    ForEach(piecePulse, id: \.self) { cell in
                        StartPulse(diameter: unit * 0.9, color: Theme.buttonDark)
                            .position(x: (CGFloat(puzzle.col(of: cell)) + 0.5) * unit,
                                      y: (CGFloat(puzzle.row(of: cell)) + 0.5) * unit)
                    }
                    if pieceGuide.count > 1 && !(path.count == 1 && guide.count > 1) {
                        TutorialHand(points: pieceGuide.map { cell in
                            CGPoint(x: (CGFloat(puzzle.col(of: cell)) + 0.5) * unit,
                                    y: (CGFloat(puzzle.row(of: cell)) + 0.5) * unit)
                        }, unit: unit, color: Theme.buttonDark,
                                     jumps: Set(pieceGuide.indices.dropFirst().filter {
                                         !puzzle.adjacent(pieceGuide[$0 - 1], pieceGuide[$0])
                                     }))
                        .frame(width: width, height: height)
                        .allowsHitTesting(false)
                    }
                }
                if path.count == 1 && reveal == 0 {
                    StartPulse(diameter: unit * 0.86, color: yarn.main)
                        .position(x: (CGFloat(puzzle.col(of: puzzle.startCell)) + 0.5) * unit,
                                  y: (CGFloat(puzzle.row(of: puzzle.startCell)) + 0.5) * unit)
                    if guide.count > 1 {
                        TutorialHand(points: guide.map { cell in
                            CGPoint(x: (CGFloat(puzzle.col(of: cell)) + 0.5) * unit,
                                    y: (CGFloat(puzzle.row(of: cell)) + 0.5) * unit)
                        }, unit: unit, color: yarn.main)
                        .frame(width: width, height: height)
                    }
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
        .accessibilityLabel("Board, \(puzzle.rows) by \(puzzle.cols), \(path.count) of \(puzzle.openCount) holes stitched")
    }
}

extension BoardView {
    /// Purl blinks for a moment every four seconds while waiting.
    static func mood(_ mood: PurlMood, at date: Date, idle: Bool) -> PurlMood {
        guard idle, mood == .normal else { return mood }
        let phase = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 4)
        return phase < 0.2 ? .blink : .normal
    }
}

/// Ring that breathes around button 1 until the first stitch.
struct StartPulse: View {
    let diameter: CGFloat
    var color: Color = Theme.yarn
    @State var on = false

    var body: some View {
        Circle()
            .stroke(color, lineWidth: 3)
            .frame(width: diameter, height: diameter)
            .scaleEffect(on ? 1.4 : 0.95)
            .opacity(on ? 0 : 0.9)
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.easeOut(duration: 1.3).repeatForever(autoreverses: false)) { on = true }
            }
    }
}

/// A hand that traces the first run, from button 1 toward button 2, until the
/// player makes the first stitch.
struct TutorialHand: View {
    let points: [CGPoint]
    let unit: CGFloat
    let color: Color
    /// Indices `i` where the step from `points[i - 1]` to `points[i]` is a needle-hole
    /// jump: no thread is drawn across it and the hand pops straight over.
    var jumps: Set<Int> = []

    private let cycle = 2.8

    var body: some View {
        // Screenshots hold the hand three quarters of the way along, so CI shots are stable.
        let pinned = Ads.screenshotMode
        TimelineView(.animation) { timeline in
            let phase = pinned
                ? 1.7 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: cycle)
            let travel = min(1, max(0, (phase - 0.4) / 1.7))
            let fade = phase < 0.3 ? phase / 0.3 : (phase > cycle - 0.4 ? max(0, (cycle - phase) / 0.4) : 1)
            let tip = TutorialHand.point(along: points, at: travel, jumps: jumps)
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    guard points.count > 1 else { return }
                    var ghost = Path()
                    ghost.move(to: points[0])
                    for (i, p) in points.enumerated().dropFirst() {
                        if jumps.contains(i) { ghost.move(to: p) } else { ghost.addLine(to: p) }
                    }
                    context.stroke(ghost, with: .color(color.opacity(0.35)),
                                   style: StrokeStyle(lineWidth: unit * 0.18, lineCap: .round, lineJoin: .round,
                                                      dash: [unit * 0.12, unit * 0.16]))
                    context.stroke(ghost.trimmedPath(from: 0, to: CGFloat(travel)), with: .color(color.opacity(0.55)),
                                   style: StrokeStyle(lineWidth: unit * 0.32, lineCap: .round, lineJoin: .round))
                    // A jump shows as a light arc between the two needle holes.
                    for i in jumps where i > 0 && i < points.count {
                        let a = points[i - 1], b = points[i]
                        var arc = Path()
                        arc.move(to: a)
                        let mid = CGPoint(x: (a.x + b.x) / 2 - (b.y - a.y) * 0.25,
                                          y: (a.y + b.y) / 2 + (b.x - a.x) * 0.25)
                        arc.addQuadCurve(to: b, control: mid)
                        context.stroke(arc, with: .color(color.opacity(0.3)),
                                       style: StrokeStyle(lineWidth: unit * 0.06, lineCap: .round,
                                                          dash: [unit * 0.05, unit * 0.1]))
                    }
                }
                Image(systemName: "hand.point.up.left.fill")
                    .font(.system(size: unit * 0.62))
                    .foregroundStyle(Theme.ink)
                    .shadow(color: .white, radius: 0, x: 1, y: 1)
                    .position(x: tip.x + unit * 0.2, y: tip.y + unit * 0.26)
            }
            .opacity(fade)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Point at fraction `t` (0...1) of the polyline's length.
    static func point(along points: [CGPoint], at t: Double, jumps: Set<Int> = []) -> CGPoint {
        guard let first = points.first else { return .zero }
        guard points.count > 1 else { return first }
        var lengths: [CGFloat] = []
        for i in 1..<points.count {
            lengths.append(jumps.contains(i) ? 0 : hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y))
        }
        var remaining = CGFloat(max(0, min(1, t))) * lengths.reduce(0, +)
        for i in 1..<points.count {
            let segment = lengths[i - 1]
            if remaining <= segment || i == points.count - 1 {
                let f = segment > 0 ? min(1, remaining / segment) : 0
                return CGPoint(x: points[i - 1].x + (points[i].x - points[i - 1].x) * f,
                               y: points[i - 1].y + (points[i].y - points[i - 1].y) * f)
            }
            remaining -= segment
        }
        return points[points.count - 1]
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
    let yarn: Yarn
    var needle: SewingItem? = nil
    var buttons: SewingItem? = nil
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
        for cell in 0..<puzzle.cellCount where !onLine.contains(cell) && puzzle.numbers[cell] == nil
            && !puzzle.thimbles.contains(cell) && puzzle.straights.contains(cell) == false
            && puzzle.ribbons[cell] == nil && puzzle.tunnels[cell] == nil {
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

        // Sewing-box pieces (1.4), under the yarn.
        PiecePainter.paint(&context, puzzle: puzzle, onLine: onLine, unit: unit, center: center, rect: cellRect,
                           flashCell: flashCell)

        // Purl's yarn. A needle-hole tunnel is a jump, not a line across the cloth.
        if path.count > 1 {
            var line = Path()
            line.move(to: center(path[0]))
            var last = path[0]
            for cell in path.dropFirst() {
                if puzzle.adjacent(last, cell) { line.addLine(to: center(cell)) } else { line.move(to: center(cell)) }
                last = cell
            }
            let fade = 1 - min(1, reveal) * 0.92
            context.stroke(line, with: .color(yarn.dark.opacity(fade)),
                           style: StrokeStyle(lineWidth: unit * 0.56, lineCap: .round, lineJoin: .round))
            context.stroke(line, with: .color(yarn.main.opacity(fade)),
                           style: StrokeStyle(lineWidth: unit * 0.46, lineCap: .round, lineJoin: .round))
            context.stroke(line, with: .color(yarn.light.opacity(fade)),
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
            var fill = sewn ? Theme.sewn : (buttons?.main ?? Theme.button)
            var rim = sewn ? Theme.sewnDark : (buttons?.accent ?? Theme.buttonDark)
            var ink = sewn ? Color.white : Art.buttonInk(for: buttons)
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
            let length = max(0.001, hypot(b.x - a.x, b.y - a.y))
            let direction = CGVector(dx: (b.x - a.x) / length, dy: (b.y - a.y) / length)
            Art.purlHead(context, center: b, radius: unit * 0.38, direction: direction, mood: mood, yarn: yarn, needle: needle)
        }
    }
}

/// Draws the 1.4 pieces: thimbles on closed holes, ribbons pointing the way out,
/// two-hole buttons the line passes straight through, needle holes in matching pairs.
enum PiecePainter {
    /// Pair colours for needle holes, in pair order.
    static let tunnelColors: [Color] = [Theme.sewn, Theme.sageDark, Theme.wood]

    static func paint(_ context: inout GraphicsContext, puzzle: Puzzle, onLine: Set<Int>, unit: CGFloat,
                      center: (Int) -> CGPoint, rect: (Int) -> CGRect, flashCell: Int? = nil) {
        for cell in puzzle.thimbles.sorted() {
            thimble(&context, at: center(cell), unit: unit, knocked: flashCell == cell)
        }
        for (cell, direction) in puzzle.ribbons where !onLine.contains(cell) {
            ribbon(&context, at: center(cell), direction: direction, unit: unit)
        }
        for cell in puzzle.straights.sorted() where !onLine.contains(cell) {
            twoHoleButton(&context, at: center(cell), unit: unit)
        }
        var pairIndex: [Int: Int] = [:]
        for cell in puzzle.tunnels.keys.sorted() where pairIndex[cell] == nil {
            let index = pairIndex.count / 2
            pairIndex[cell] = index
            if let partner = puzzle.tunnels[cell] { pairIndex[partner] = index }
        }
        for (cell, index) in pairIndex {
            needleHole(&context, at: center(cell), unit: unit,
                       color: tunnelColors[index % tunnelColors.count], sewn: onLine.contains(cell))
        }
    }

    /// `knocked`: the yarn just bumped into it; it blushes like a refused button.
    static func thimble(_ context: inout GraphicsContext, at p: CGPoint, unit: CGFloat, knocked: Bool = false) {
        if knocked {
            let r = unit * 0.44
            context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                         with: .color(Theme.rose.opacity(0.35)))
        }
        let w = unit * 0.5
        let h = unit * 0.56
        let body = CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h)
        var dome = Path()
        dome.move(to: CGPoint(x: body.minX, y: body.maxY))
        dome.addLine(to: CGPoint(x: body.minX + w * 0.06, y: body.minY + w * 0.42))
        dome.addQuadCurve(to: CGPoint(x: body.maxX - w * 0.06, y: body.minY + w * 0.42),
                          control: CGPoint(x: p.x, y: body.minY - h * 0.18))
        dome.addLine(to: CGPoint(x: body.maxX, y: body.maxY))
        dome.closeSubpath()
        context.fill(dome, with: .color(knocked ? Theme.rose : Theme.hole))
        context.stroke(dome, with: .color(knocked ? Theme.yarnDark : Theme.wood.opacity(0.7)), lineWidth: unit * 0.035)
        var dots = Path()
        let r = unit * 0.028
        for row in 0..<3 {
            for col in 0..<3 {
                let x = body.minX + w * (0.28 + 0.22 * CGFloat(col))
                let y = body.minY + h * (0.42 + 0.17 * CGFloat(row))
                dots.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
            }
        }
        context.fill(dots, with: .color(Theme.wood.opacity(0.45)))
        let rim = CGRect(x: body.minX - unit * 0.03, y: body.maxY - unit * 0.07, width: w + unit * 0.06, height: unit * 0.09)
        context.fill(Path(roundedRect: rim, cornerRadius: unit * 0.04), with: .color(Theme.wood.opacity(0.75)))
    }

    static func ribbon(_ context: inout GraphicsContext, at p: CGPoint, direction: Direction, unit: CGFloat) {
        let angle: CGFloat
        switch direction {
        case .right: angle = 0
        case .down: angle = .pi / 2
        case .left: angle = .pi
        case .up: angle = -.pi / 2
        }
        var shape = Path()
        // A ribbon tail and a bold chevron pointing the way out.
        shape.move(to: CGPoint(x: -0.26, y: -0.12))
        shape.addLine(to: CGPoint(x: -0.02, y: -0.12))
        shape.addLine(to: CGPoint(x: -0.02, y: -0.24))
        shape.addLine(to: CGPoint(x: 0.28, y: 0))
        shape.addLine(to: CGPoint(x: -0.02, y: 0.24))
        shape.addLine(to: CGPoint(x: -0.02, y: 0.12))
        shape.addLine(to: CGPoint(x: -0.26, y: 0.12))
        shape.addLine(to: CGPoint(x: -0.18, y: 0))
        shape.closeSubpath()
        let transform = CGAffineTransform(translationX: p.x, y: p.y)
            .rotated(by: angle)
            .scaledBy(x: unit, y: unit)
        let placed = shape.applying(transform)
        context.fill(placed, with: .color(Theme.rose))
        context.stroke(placed, with: .color(Theme.yarnDark.opacity(0.8)), lineWidth: unit * 0.03)
    }

    static func twoHoleButton(_ context: inout GraphicsContext, at p: CGPoint, unit: CGFloat) {
        let r = unit * 0.27
        let disc = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
        context.fill(disc, with: .color(Theme.thread))
        context.stroke(disc, with: .color(Theme.sageDark), lineWidth: unit * 0.045)
        let inner = Path(ellipseIn: CGRect(x: p.x - r * 0.72, y: p.y - r * 0.72, width: r * 1.44, height: r * 1.44))
        context.stroke(inner, with: .color(Theme.sage.opacity(0.6)), lineWidth: unit * 0.02)
        var holes = Path()
        let hr = unit * 0.05
        for dx in [-r * 0.36, r * 0.36] {
            holes.addEllipse(in: CGRect(x: p.x + dx - hr, y: p.y - hr, width: hr * 2, height: hr * 2))
        }
        context.fill(holes, with: .color(Theme.sageDark))
    }

    static func needleHole(_ context: inout GraphicsContext, at p: CGPoint, unit: CGFloat, color: Color, sewn: Bool) {
        let r = unit * 0.3
        let ring = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
        context.stroke(ring, with: .color(color.opacity(sewn ? 0.5 : 1)),
                       style: StrokeStyle(lineWidth: unit * 0.07, dash: [unit * 0.1, unit * 0.07]))
        let hr = unit * 0.13
        let hole = Path(ellipseIn: CGRect(x: p.x - hr, y: p.y - hr, width: hr * 2, height: hr * 2))
        context.fill(hole, with: .color(color.opacity(sewn ? 0.4 : 0.85)))
    }
}

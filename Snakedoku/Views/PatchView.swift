import SwiftUI

enum PatchPainter {
    /// One cell of fabric: a colour plus a motif, so runs differ by pattern as
    /// well as by colour (colour-blind players can tell them apart).
    static func fabric(_ context: GraphicsContext, rect: CGRect, color: Color, motif: PatchDesign.Motif) {
        context.fill(Path(rect), with: .color(color))
        let s = rect.width
        var c = context
        c.clip(to: Path(rect))
        switch motif {
        case .plain:
            break
        case .stripes:
            var lines = Path()
            var t: CGFloat = -s
            while t < s {
                lines.move(to: CGPoint(x: rect.minX + t, y: rect.maxY))
                lines.addLine(to: CGPoint(x: rect.minX + t + s, y: rect.minY))
                t += s / 4
            }
            c.stroke(lines, with: .color(.white.opacity(0.2)), lineWidth: max(0.6, s * 0.07))
        case .dots:
            let r = max(0.6, s * 0.07)
            for (fx, fy) in [(0.25, 0.25), (0.75, 0.25), (0.5, 0.5), (0.25, 0.75), (0.75, 0.75)] {
                let x = rect.minX + s * CGFloat(fx)
                let y = rect.minY + rect.height * CGFloat(fy)
                c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                       with: .color(.white.opacity(0.3)))
            }
        case .check:
            let half = CGSize(width: rect.width / 2, height: rect.height / 2)
            c.fill(Path(CGRect(origin: rect.origin, size: half)), with: .color(.black.opacity(0.1)))
            c.fill(Path(CGRect(x: rect.midX, y: rect.midY, width: half.width, height: half.height)),
                   with: .color(.black.opacity(0.1)))
        }
    }

    static func paint(_ context: GraphicsContext, design: PatchDesign, size: CGSize, buttons: Bool) {
        let cols = CGFloat(design.cols)
        let rows = CGFloat(design.rows)
        let unit = min(size.width / cols, size.height / rows)
        let ox = (size.width - unit * cols) / 2
        let oy = (size.height - unit * rows) / 2
        func rect(_ cell: Int) -> CGRect {
            CGRect(x: ox + CGFloat(cell % design.cols) * unit, y: oy + CGFloat(cell / design.cols) * unit,
                   width: unit, height: unit)
        }
        func center(_ cell: Int) -> CGPoint {
            let r = rect(cell)
            return CGPoint(x: r.midX, y: r.midY)
        }

        // Thimble holes (1.4) are not part of the line: they stay plain linen.
        let sewn = Set(design.solution)
        for cell in 0..<(design.rows * design.cols) where cell < design.run.count {
            guard sewn.isEmpty || sewn.contains(cell) else {
                context.fill(Path(rect(cell)), with: .color(Theme.linen))
                continue
            }
            let run = design.run[cell]
            fabric(context, rect: rect(cell).insetBy(dx: -0.3, dy: -0.3), color: design.colors[run], motif: design.motifs[run])
        }

        // Seams where one run of fabric meets another.
        var seams = Path()
        for cell in 0..<(design.rows * design.cols) where cell < design.run.count {
            let r = rect(cell)
            let col = cell % design.cols
            if col < design.cols - 1, cell + 1 < design.run.count, design.run[cell + 1] != design.run[cell] {
                seams.move(to: CGPoint(x: r.maxX, y: r.minY))
                seams.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            }
            if cell + design.cols < design.run.count, design.run[cell + design.cols] != design.run[cell] {
                seams.move(to: CGPoint(x: r.minX, y: r.maxY))
                seams.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            }
        }
        context.stroke(seams, with: .color(.black.opacity(0.16)), lineWidth: max(0.5, unit * 0.04))

        // The yarn stays on as a running stitch.
        if design.solution.count > 1 {
            var stitch = Path()
            stitch.move(to: center(design.solution[0]))
            var last = design.solution[0]
            for cell in design.solution.dropFirst() {
                // A needle-hole tunnel (1.4) is a jump, not a stitch across the patch.
                let adjacent = abs(cell / design.cols - last / design.cols) + abs(cell % design.cols - last % design.cols) == 1
                if adjacent { stitch.addLine(to: center(cell)) } else { stitch.move(to: center(cell)) }
                last = cell
            }
            context.stroke(stitch, with: .color(Theme.thread),
                           style: StrokeStyle(lineWidth: max(0.8, unit * 0.08), lineCap: .round, lineJoin: .round,
                                              dash: [unit * 0.2, unit * 0.13]))
        }

        if buttons {
            for (cell, number) in design.buttons {
                let p = center(cell)
                let r = unit * 0.27
                let disc = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
                context.fill(disc, with: .color(Theme.thread))
                context.stroke(disc, with: .color(Theme.dash), lineWidth: max(0.5, unit * 0.03))
                let label = Text("\(number)")
                    .font(.system(size: unit * 0.26, weight: .heavy, design: .rounded))
                    .foregroundColor(Theme.buttonText)
                context.draw(label, at: p)
            }
        }
    }
}

struct PatchView: View {
    let design: PatchDesign
    var buttons = false

    var body: some View {
        Canvas { context, size in
            PatchPainter.paint(context, design: design, size: size, buttons: buttons)
        }
        .aspectRatio(CGFloat(design.cols) / CGFloat(design.rows), contentMode: .fit)
        .accessibilityLabel("Fabric patch")
    }
}

/// A patch finished with all three spools: a gold running stitch just inside its edge (1.2.2).
struct GoldStitch: ViewModifier {
    let on: Bool
    let size: CGFloat
    var radius: CGFloat = 0

    func body(content: Content) -> some View {
        content.overlay {
            if on {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .inset(by: max(2, size * 0.07))
                    .stroke(Theme.button, style: StrokeStyle(lineWidth: max(1.6, size * 0.05), lineCap: .round,
                                                              dash: [max(3, size * 0.09), max(2.5, size * 0.07)]))
                    .shadow(color: Theme.buttonDark.opacity(0.7), radius: 0.6)
                    .allowsHitTesting(false)
            }
        }
    }
}

extension View {
    func goldStitch(_ on: Bool, size: CGFloat, radius: CGFloat = 0) -> some View {
        modifier(GoldStitch(on: on, size: size, radius: radius))
    }
}

/// A chapter's quilt: 4 x 6 slots, stitched patches in colour, the next slot
/// marked, the rest plain linen. Flawless patches carry a gold stitch.
struct QuiltView: View {
    let chapter: Chapter
    /// The next level to play; levels below it are stitched.
    let nextLevel: Int
    var cell: CGFloat = 58
    var gap: CGFloat = 6
    /// Levels finished with all three spools.
    var flawless: Set<Int> = []

    var body: some View {
        VStack(spacing: gap) {
            ForEach(0..<6, id: \.self) { row in
                HStack(spacing: gap) {
                    ForEach(0..<4, id: \.self) { col in
                        slot(chapter.firstLevel + row * 4 + col)
                    }
                }
            }
        }
        .padding(cell * 0.24)
        .background(Theme.linenDeep, in: RoundedRectangle(cornerRadius: cell * 0.3, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cell * 0.3, style: .continuous)
                .stroke(Theme.dash, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(chapter.title) quilt, \(stitched) of \(Chapter.size) patches stitched")
    }

    private var stitched: Int {
        max(0, min(Chapter.size, nextLevel - chapter.firstLevel))
    }

    @ViewBuilder
    private func slot(_ level: Int) -> some View {
        if level < nextLevel, let design = PatchDesign.forLevel(level) {
            PatchView(design: design)
                .frame(width: cell, height: cell)
                .clipShape(RoundedRectangle(cornerRadius: cell * 0.1, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: cell * 0.1, style: .continuous).stroke(Theme.thread, lineWidth: 2))
                .goldStitch(flawless.contains(level), size: cell, radius: cell * 0.1)
        } else if level == nextLevel {
            RoundedRectangle(cornerRadius: cell * 0.1, style: .continuous)
                .fill(Theme.blush)
                .overlay(
                    RoundedRectangle(cornerRadius: cell * 0.1, style: .continuous)
                        .stroke(Theme.yarn, style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                )
                .overlay(
                    Text("\(level)")
                        .font(Theme.ui(max(9, cell * 0.22), .heavy))
                        .foregroundStyle(Theme.yarnDark)
                )
                .frame(width: cell, height: cell)
        } else {
            RoundedRectangle(cornerRadius: cell * 0.1, style: .continuous)
                .fill(Theme.linen)
                .overlay(
                    RoundedRectangle(cornerRadius: cell * 0.1, style: .continuous)
                        .stroke(Theme.dash, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                )
                .frame(width: cell, height: cell)
        }
    }
}

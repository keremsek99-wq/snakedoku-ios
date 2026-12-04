import SwiftUI

enum PurlMood: Equatable {
    case normal, happy, tangled
}

/// Purl, Nine and Düğüm, drawn from code. Each figure is authored in its own
/// small coordinate box (like an SVG viewBox) and scaled to fit.
enum Art {
    private static var pathCache: [String: Path] = [:]

    static func p(_ d: String) -> Path {
        if let hit = pathCache[d] { return hit }
        let made = SVGPath.make(d)
        pathCache[d] = made
        return made
    }

    /// A context scaled so that `box` fits `size`, centred.
    static func fit(_ context: GraphicsContext, box: CGSize, in size: CGSize) -> GraphicsContext {
        var c = context
        let k = min(size.width / box.width, size.height / box.height)
        c.translateBy(x: (size.width - box.width * k) / 2, y: (size.height - box.height * k) / 2)
        c.scaleBy(x: k, y: k)
        return c
    }

    static func fill(_ c: GraphicsContext, _ d: String, _ color: Color) {
        c.fill(p(d), with: .color(color))
    }

    static func stroke(_ c: GraphicsContext, _ d: String, _ color: Color, _ width: CGFloat, dash: [CGFloat] = []) {
        c.stroke(p(d), with: .color(color),
                 style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round, dash: dash))
    }

    static func circle(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
        c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(color))
    }

    static func ellipse(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ color: Color) {
        c.fill(Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)), with: .color(color))
    }

    // MARK: - Purl

    /// Purl's head: a yarn ball with button eyes and Nine's needle stuck in it.
    static func purlHead(_ c: GraphicsContext, center p: CGPoint, radius hr: CGFloat, direction d: CGVector, mood: PurlMood) {
        let lw = hr * 0.13
        let head = Path(ellipseIn: CGRect(x: p.x - hr, y: p.y - hr, width: hr * 2, height: hr * 2))
        c.fill(head, with: .color(Theme.yarn))
        c.stroke(head, with: .color(Theme.yarnDark), lineWidth: lw)

        var needle = Path()
        needle.move(to: CGPoint(x: p.x - hr * 0.2, y: p.y - hr * 0.55))
        needle.addLine(to: CGPoint(x: p.x + hr * 0.55, y: p.y - hr * 1.35))
        c.stroke(needle, with: .color(Theme.needle), style: StrokeStyle(lineWidth: lw, lineCap: .round))
        let eyeOfNeedle = CGRect(x: p.x + hr * 0.4, y: p.y - hr * 1.45, width: hr * 0.2, height: hr * 0.34)
        c.stroke(Path(ellipseIn: eyeOfNeedle), with: .color(Theme.needle), lineWidth: lw * 0.55)

        let er = hr * 0.29
        for side in [-1.0, 1.0] {
            let s = CGFloat(side)
            let ex = p.x + d.dx * hr * 0.3 - d.dy * hr * 0.45 * s
            let ey = p.y + d.dy * hr * 0.3 + d.dx * hr * 0.45 * s
            switch mood {
            case .happy:
                var arc = Path()
                arc.move(to: CGPoint(x: ex - er, y: ey))
                arc.addQuadCurve(to: CGPoint(x: ex + er, y: ey), control: CGPoint(x: ex, y: ey - er * 1.2))
                c.stroke(arc, with: .color(Theme.ink), style: StrokeStyle(lineWidth: lw * 0.9, lineCap: .round))
            case .normal, .tangled:
                let r = mood == .tangled ? er * 1.25 : er
                let eye = Path(ellipseIn: CGRect(x: ex - r, y: ey - r, width: r * 2, height: r * 2))
                c.fill(eye, with: .color(Theme.thread))
                c.stroke(eye, with: .color(Theme.ink), lineWidth: lw * 0.55)
                if mood == .tangled {
                    circle(c, ex, ey, r * 0.28, Theme.ink)
                } else {
                    // Button eyes: two thread holes.
                    circle(c, ex - er * 0.3, ey, er * 0.16, Theme.ink)
                    circle(c, ex + er * 0.3, ey, er * 0.16, Theme.ink)
                }
            }
        }

        if mood == .tangled {
            // A little knot beside the head.
            let k = hr * 0.8
            let x = p.x + hr
            let y = p.y - k * 0.2
            var knot = Path()
            knot.move(to: CGPoint(x: x, y: y))
            knot.addCurve(to: CGPoint(x: x + k * 0.4, y: y + k * 0.7),
                          control1: CGPoint(x: x + k * 0.9, y: y - k * 1.2),
                          control2: CGPoint(x: x + k * 1.6, y: y + k * 0.4))
            knot.addCurve(to: CGPoint(x: x + k * 1.3, y: y - k * 0.4),
                          control1: CGPoint(x: x - k * 0.7, y: y + k),
                          control2: CGPoint(x: x + k * 0.2, y: y - k * 0.9))
            c.stroke(knot, with: .color(Theme.yarnDark), style: StrokeStyle(lineWidth: lw * 1.1, lineCap: .round))
        }
    }

    /// A length of yarn body along an SVG path: rim, body and twist.
    static func yarn(_ c: GraphicsContext, _ d: String, width: CGFloat) {
        stroke(c, d, Theme.yarnDark, width * 1.25)
        stroke(c, d, Theme.yarn, width)
        stroke(c, d, Theme.yarnLight, width * 0.22, dash: [width * 0.22, width * 0.4])
    }

    /// Full-body Purl in a 220 x 170 box.
    static func purl(_ c: GraphicsContext, mood: PurlMood = .normal) {
        yarn(c, "M20 140c30-40 70 10 100-30s50-30 60-60", width: 24)
        stroke(c, "M8 150c-6 6 -2 14 6 12", Theme.yarn, 5)
        purlHead(c, center: CGPoint(x: 180, y: 46), radius: 30, direction: CGVector(dx: 0.2, dy: -1), mood: mood)
    }

    /// Purl peeking over an edge, 74 x 60 box.
    static func purlPeek(_ c: GraphicsContext) {
        yarn(c, "M6 52c10-14 26-14 34-4s20 8 26-6", width: 12)
        purlHead(c, center: CGPoint(x: 62, y: 26), radius: 13, direction: CGVector(dx: 0.4, dy: -1), mood: .normal)
    }

    /// Purl stretching after a finished patch, 96 x 72 box.
    static func purlHappy(_ c: GraphicsContext) {
        yarn(c, "M8 62c14-4 22-18 38-14s22 6 30-10", width: 12)
        purlHead(c, center: CGPoint(x: 78, y: 30), radius: 15, direction: CGVector(dx: 0.3, dy: -1), mood: .happy)
    }

    // MARK: - Nine (170 x 170 box)

    static func nine(_ c: GraphicsContext) {
        fill(c, "M30 170c4-40 26-58 55-58s51 18 55 58z", Theme.sage)
        stroke(c, "M62 118l23 20 23-20", Theme.sageDark, 3)
        circle(c, 85, 74, 38, Theme.skin)
        // Yemeni headscarf with an oya edge.
        fill(c, "M44 78c-2-34 18-52 41-52s43 18 41 52c-6-14-20-22-41-22s-35 8-41 22z", Theme.sewn)
        for i in 0..<9 {
            let lift: CGFloat = (i > 1 && i < 7) ? 4 : 0
            circle(c, 48 + CGFloat(i) * 9.4, 60 - lift, 3, Theme.button)
        }
        stroke(c, "M44 78c-6 20 0 40 10 46", Theme.sewn, 7)
        stroke(c, "M126 78c6 20 0 40-10 46", Theme.sewn, 7)
        // Round glasses and smiling eyes.
        let glass = { (x: CGFloat) -> Path in Path(ellipseIn: CGRect(x: x - 10, y: 70, width: 20, height: 20)) }
        c.stroke(glass(71), with: .color(Theme.ink), lineWidth: 2.4)
        c.stroke(glass(99), with: .color(Theme.ink), lineWidth: 2.4)
        stroke(c, "M81 80h8", Theme.ink, 2.4)
        stroke(c, "M66 81q5-4 10 0M94 81q5-4 10 0", Theme.ink, 2)
        stroke(c, "M74 98q11 9 22 0", Theme.yarnDark, 2.6)
        circle(c, 62, 94, 5, Theme.rose.opacity(0.6))
        circle(c, 108, 94, 5, Theme.rose.opacity(0.6))
    }

    // MARK: - Düğüm the kitten (170 x 170 box)

    static func kitten(_ c: GraphicsContext, asleep: Bool = false, withYarn: Bool = true) {
        stroke(c, "M120 150c30 0 40-26 24-40", Color(hex: 0xC98A4B), 10)
        ellipse(c, 88, 128, 44, 32, Theme.kitten)
        circle(c, 78, 82, 34, Theme.kitten)
        fill(c, "M50 64l-4-30 24 16zM106 64l4-30-24 16z", Theme.kitten)
        fill(c, "M54 58l-2-16 12 9zM102 58l2-16-12 9z", Theme.rose)
        stroke(c, "M66 66l6 8M90 66l-6 8M78 60v10", Theme.kittenStripe, 3)
        if asleep {
            stroke(c, "M60 88q6 5 12 0M84 88q6 5 12 0", Theme.ink, 2.4)
        } else {
            ellipse(c, 66, 86, 6, 8, Theme.ink)
            ellipse(c, 90, 86, 6, 8, Theme.ink)
            circle(c, 68, 83, 2, .white)
            circle(c, 92, 83, 2, .white)
        }
        stroke(c, "M74 98l4 3 4-3", Theme.ink, 2)
        if withYarn {
            circle(c, 40, 138, 20, Theme.yarn)
            c.stroke(Path(ellipseIn: CGRect(x: 20, y: 118, width: 40, height: 40)), with: .color(Theme.yarnDark), lineWidth: 2.5)
            stroke(c, "M24 130c10 6 22 4 32-6M22 144c14 2 26-4 34-14M30 154c10-6 18-14 22-26", Theme.yarnLight, 2.5)
            stroke(c, "M58 132c14-14 24 10 40-4s4-24 18-26", Theme.yarn, 4)
        }
    }

    /// Düğüm's head and paws over an edge, pawing at the yarn. 96 x 74 box.
    static func kittenPeek(_ c: GraphicsContext) {
        fill(c, "M22 34l-3-24 19 13zM70 34l3-24-19 13z", Theme.kitten)
        fill(c, "M25 30l-1-12 9 7zM67 30l1-12-9 7z", Theme.rose)
        ellipse(c, 46, 48, 30, 27, Theme.kitten)
        stroke(c, "M38 30l4 6M54 30l-4 6M46 26v7", Theme.kittenStripe, 2.5)
        ellipse(c, 36, 48, 5, 6.5, Theme.ink)
        ellipse(c, 56, 48, 5, 6.5, Theme.ink)
        circle(c, 37.5, 45.5, 1.6, .white)
        circle(c, 57.5, 45.5, 1.6, .white)
        stroke(c, "M42 58l4 3 4-3", Theme.ink, 1.8)
        stroke(c, "M4 70c10-14 22 6 34-6s20 4 30-4 18 2 26-6", Theme.yarn, 4)
        ellipse(c, 24, 70, 9, 6, Theme.kitten)
        ellipse(c, 68, 70, 9, 6, Theme.kitten)
    }
}

/// Draws one of the figures above at any size.
struct ArtView: View {
    let box: CGSize
    let draw: (GraphicsContext) -> Void

    var body: some View {
        Canvas { context, size in
            draw(Art.fit(context, box: box, in: size))
        }
        .aspectRatio(box.width / box.height, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

extension ArtView {
    static func purl(mood: PurlMood = .normal) -> ArtView {
        ArtView(box: CGSize(width: 220, height: 170)) { Art.purl($0, mood: mood) }
    }
    static func purlPeek() -> ArtView {
        ArtView(box: CGSize(width: 74, height: 60)) { Art.purlPeek($0) }
    }
    static func purlHappy() -> ArtView {
        ArtView(box: CGSize(width: 96, height: 72)) { Art.purlHappy($0) }
    }
    static func nine() -> ArtView {
        ArtView(box: CGSize(width: 170, height: 170)) { Art.nine($0) }
    }
    static func kitten(asleep: Bool = false, withYarn: Bool = true) -> ArtView {
        ArtView(box: CGSize(width: 170, height: 170)) { Art.kitten($0, asleep: asleep, withYarn: withYarn) }
    }
    static func kittenPeek() -> ArtView {
        ArtView(box: CGSize(width: 96, height: 74)) { Art.kittenPeek($0) }
    }
}

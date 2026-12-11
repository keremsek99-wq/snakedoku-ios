import SwiftUI

enum PurlMood: Equatable {
    case normal, happy, tangled, blink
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
    static func purlHead(_ c: GraphicsContext, center p: CGPoint, radius hr: CGFloat, direction d: CGVector, mood: PurlMood,
                         yarn: Yarn = .terracotta, needle: SewingItem? = nil) {
        let lw = hr * 0.13
        let head = Path(ellipseIn: CGRect(x: p.x - hr, y: p.y - hr, width: hr * 2, height: hr * 2))
        c.fill(head, with: .color(yarn.main))
        c.stroke(head, with: .color(yarn.dark), lineWidth: lw)

        Art.needle(c, from: CGPoint(x: p.x - hr * 0.2, y: p.y - hr * 0.55),
                   to: CGPoint(x: p.x + hr * 0.55, y: p.y - hr * 1.35), width: lw, item: needle)

        let er = hr * 0.29
        for side in [-1.0, 1.0] {
            let s = CGFloat(side)
            let ex = p.x + d.dx * hr * 0.3 - d.dy * hr * 0.45 * s
            let ey = p.y + d.dy * hr * 0.3 + d.dx * hr * 0.45 * s
            switch mood {
            case .blink:
                var lid = Path()
                lid.move(to: CGPoint(x: ex - er * 0.9, y: ey))
                lid.addLine(to: CGPoint(x: ex + er * 0.9, y: ey))
                c.stroke(lid, with: .color(Theme.ink), style: StrokeStyle(lineWidth: lw * 0.9, lineCap: .round))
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
            c.stroke(knot, with: .color(yarn.dark), style: StrokeStyle(lineWidth: lw * 1.1, lineCap: .round))
        }
    }

    /// A length of yarn body along an SVG path: rim, body and twist.
    static func yarn(_ c: GraphicsContext, _ d: String, width: CGFloat, yarn: Yarn = .terracotta) {
        stroke(c, d, yarn.dark, width * 1.25)
        stroke(c, d, yarn.main, width)
        stroke(c, d, yarn.light, width * 0.22, dash: [width * 0.22, width * 0.4])
    }

    /// Full-body Purl in a 220 x 170 box.
    static func purl(_ c: GraphicsContext, mood: PurlMood = .normal, yarn colour: Yarn = .terracotta, needle: SewingItem? = nil) {
        yarn(c, "M20 140c30-40 70 10 100-30s50-30 60-60", width: 24, yarn: colour)
        stroke(c, "M8 150c-6 6 -2 14 6 12", colour.main, 5)
        purlHead(c, center: CGPoint(x: 180, y: 46), radius: 30, direction: CGVector(dx: 0.2, dy: -1), mood: mood,
                 yarn: colour, needle: needle)
    }

    /// Purl peeking over an edge, 74 x 60 box.
    static func purlPeek(_ c: GraphicsContext, yarn colour: Yarn = .terracotta, needle: SewingItem? = nil) {
        yarn(c, "M6 52c10-14 26-14 34-4s20 8 26-6", width: 12, yarn: colour)
        purlHead(c, center: CGPoint(x: 62, y: 26), radius: 13, direction: CGVector(dx: 0.4, dy: -1), mood: .normal,
                 yarn: colour, needle: needle)
    }

    /// Purl stretching after a finished patch, 96 x 72 box.
    static func purlHappy(_ c: GraphicsContext, yarn colour: Yarn = .terracotta, needle: SewingItem? = nil) {
        yarn(c, "M8 62c14-4 22-18 38-14s22 6 30-10", width: 12, yarn: colour)
        purlHead(c, center: CGPoint(x: 78, y: 30), radius: 15, direction: CGVector(dx: 0.3, dy: -1), mood: .happy,
                 yarn: colour, needle: needle)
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

    // MARK: - Ada, the granddaughter (170 x 170 box)

    static func ada(_ c: GraphicsContext) {
        fill(c, "M48 170c2-34 16-50 37-50s35 16 37 50z", Color(hex: 0xD98C8C))
        stroke(c, "M70 124l15 12 15-12", Color(hex: 0xB86F6F), 3)
        circle(c, 50, 92, 12, Color(hex: 0x5A3A2A))
        circle(c, 120, 92, 12, Color(hex: 0x5A3A2A))
        circle(c, 85, 84, 31, Color(hex: 0xF0C4A0))
        fill(c, "M54 86c-4-30 12-46 31-46s35 16 31 46c-6-16-16-22-31-22s-25 6-31 22z", Color(hex: 0x5A3A2A))
        fill(c, "M42 84l-8-6v14zM128 84l8-6v14z", Theme.yarn)
        circle(c, 74, 88, 3.2, Theme.ink)
        circle(c, 96, 88, 3.2, Theme.ink)
        stroke(c, "M76 100q9 8 18 0", Theme.yarnDark, 2.6)
        circle(c, 64, 98, 4.5, Theme.rose.opacity(0.6))
        circle(c, 106, 98, 4.5, Theme.rose.opacity(0.6))
    }

    // MARK: - Dede, the grandfather (170 x 170 box)

    static func dede(_ c: GraphicsContext) {
        fill(c, "M26 170c4-40 28-60 59-60s55 20 59 60z", Color(hex: 0x3D5A80))
        stroke(c, "M70 112l15 16 15-16", Color(hex: 0x2C4260), 3)
        circle(c, 51, 82, 6, Color(hex: 0xE2AE88))
        circle(c, 119, 82, 6, Color(hex: 0xE2AE88))
        circle(c, 85, 80, 34, Color(hex: 0xE2AE88))
        // Flat cap.
        fill(c, "M50 66c2-22 17-32 35-32s33 10 35 32z", Color(hex: 0x6E5F50))
        ellipse(c, 92, 66, 42, 7, Color(hex: 0x55483C))
        stroke(c, "M68 84q5-4 10 0M92 84q5-4 10 0", Theme.ink, 2.2)
        circle(c, 85, 92, 5, Color(hex: 0xD39A73))
        // White moustache.
        fill(c, "M66 100c6-8 14-8 19-2c5-6 13-6 19 2c-6 6-14 6-19 1c-5 5-13 5-19-1z", Color(hex: 0xF2EEE6))
    }

    /// A context moved to (x, y) and scaled, for placing a figure inside a scene.
    static func place(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ scale: CGFloat) -> GraphicsContext {
        var k = c
        k.translateBy(x: x, y: y)
        k.scaleBy(x: scale, y: scale)
        return k
    }

    // MARK: - Düğüm the kitten (170 x 170 box)

    static func kitten(_ c: GraphicsContext, asleep: Bool = false, withYarn: Bool = true, accessory: SewingItem? = nil) {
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
        if let accessory { kittenAccessory(c, accessory, neck: CGPoint(x: 78, y: 113), crown: CGPoint(x: 78, y: 50), scale: 1) }
    }

    /// Düğüm's head and paws over an edge, pawing at the yarn. 96 x 74 box.
    static func kittenPeek(_ c: GraphicsContext, accessory: SewingItem? = nil) {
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
        if let accessory { kittenAccessory(c, accessory, neck: CGPoint(x: 46, y: 70), crown: CGPoint(x: 46, y: 22), scale: 0.75) }
    }

    // MARK: - Sewing box (1.2)

    /// Nine's needle from `a` (in the yarn) to `b` (the eye), dressed as the worn item.
    static func needle(_ c: GraphicsContext, from a: CGPoint, to b: CGPoint, width lw: CGFloat, item: SewingItem?) {
        let id = item?.id ?? "needle.steel"
        let custom = id != "needle.steel"
        let shaft = custom ? (item?.main ?? Theme.needle) : Theme.needle
        let accent = custom ? (item?.accent ?? Theme.needle) : Theme.needle
        var line = Path()
        line.move(to: a)
        line.addLine(to: b)
        let thick = id == "needle.net" ? lw * 1.7 : lw
        if id == "needle.net" {
            c.stroke(line, with: .color(accent), style: StrokeStyle(lineWidth: thick * 1.35, lineCap: .round))
        }
        c.stroke(line, with: .color(shaft), style: StrokeStyle(lineWidth: thick, lineCap: .round))
        if id == "needle.silver" || id == "needle.snowflake" {
            c.stroke(line, with: .color(.white.opacity(0.7)), style: StrokeStyle(lineWidth: thick * 0.35, lineCap: .round))
        }
        // The eye sits just below the tip, along the needle.
        let len = max(0.001, hypot(b.x - a.x, b.y - a.y))
        let ux = (b.x - a.x) / len, uy = (b.y - a.y) / len
        let eye = CGPoint(x: b.x - ux * lw * 1.1, y: b.y - uy * lw * 1.1)
        let eyePath = Path(ellipseIn: CGRect(x: eye.x - lw * 0.75, y: eye.y - lw * 1.3, width: lw * 1.5, height: lw * 2.6))
        c.stroke(eyePath, with: .color(accent), lineWidth: lw * 0.55)
        let tip = CGPoint(x: b.x + ux * lw * 1.4, y: b.y + uy * lw * 1.4)
        switch id {
        case "needle.redbead":
            circle(c, tip.x, tip.y, lw * 1.25, accent)
            circle(c, tip.x - lw * 0.35, tip.y - lw * 0.35, lw * 0.35, .white.opacity(0.8))
        case "needle.moon":
            var moon = Path(ellipseIn: CGRect(x: tip.x - lw * 1.4, y: tip.y - lw * 1.4, width: lw * 2.8, height: lw * 2.8))
            moon = moon.subtracting(Path(ellipseIn: CGRect(x: tip.x - lw * 0.7, y: tip.y - lw * 1.8, width: lw * 2.8, height: lw * 2.8)))
            c.fill(moon, with: .color(accent))
        case "needle.snowflake":
            for k in 0..<3 {
                let angle = Double(k) * .pi / 3
                let dx = CGFloat(cos(angle)) * lw * 1.4
                let dy = CGFloat(sin(angle)) * lw * 1.4
                var spoke = Path()
                spoke.move(to: CGPoint(x: tip.x - dx, y: tip.y - dy))
                spoke.addLine(to: CGPoint(x: tip.x + dx, y: tip.y + dy))
                c.stroke(spoke, with: .color(accent), style: StrokeStyle(lineWidth: lw * 0.45, lineCap: .round))
            }
        case "needle.brass", "needle.silver":
            circle(c, tip.x, tip.y, lw * 0.7, accent)
        default:
            break
        }
    }

    /// Düğüm's accessory, placed by neck and crown anchors of the drawing it sits on.
    static func kittenAccessory(_ c: GraphicsContext, _ item: SewingItem, neck n: CGPoint, crown h: CGPoint, scale s: CGFloat) {
        switch item.id {
        case "kitten.ribbon":
            var bow = Path()
            bow.move(to: n)
            bow.addLine(to: CGPoint(x: n.x - 14 * s, y: n.y - 8 * s))
            bow.addLine(to: CGPoint(x: n.x - 14 * s, y: n.y + 8 * s))
            bow.closeSubpath()
            bow.move(to: n)
            bow.addLine(to: CGPoint(x: n.x + 14 * s, y: n.y - 8 * s))
            bow.addLine(to: CGPoint(x: n.x + 14 * s, y: n.y + 8 * s))
            bow.closeSubpath()
            c.fill(bow, with: .color(item.main))
            c.stroke(bow, with: .color(item.accent), lineWidth: 1.5 * s)
            circle(c, n.x, n.y, 4 * s, item.accent)
        case "kitten.bell":
            var collar = Path()
            collar.move(to: CGPoint(x: n.x - 22 * s, y: n.y - 6 * s))
            collar.addQuadCurve(to: CGPoint(x: n.x + 22 * s, y: n.y - 6 * s), control: CGPoint(x: n.x, y: n.y + 6 * s))
            c.stroke(collar, with: .color(Theme.rose), style: StrokeStyle(lineWidth: 4 * s, lineCap: .round))
            circle(c, n.x, n.y + 5 * s, 7 * s, item.main)
            c.stroke(Path(ellipseIn: CGRect(x: n.x - 7 * s, y: n.y - 2 * s, width: 14 * s, height: 14 * s)),
                     with: .color(item.accent), lineWidth: 1.5 * s)
            circle(c, n.x, n.y + 8 * s, 1.6 * s, item.accent)
        case "kitten.scarf":
            var band = Path()
            band.move(to: CGPoint(x: n.x - 26 * s, y: n.y - 6 * s))
            band.addQuadCurve(to: CGPoint(x: n.x + 26 * s, y: n.y - 6 * s), control: CGPoint(x: n.x, y: n.y + 10 * s))
            c.stroke(band, with: .color(item.main), style: StrokeStyle(lineWidth: 10 * s, lineCap: .round))
            c.stroke(band, with: .color(item.accent), style: StrokeStyle(lineWidth: 2 * s, lineCap: .round, dash: [4 * s, 5 * s]))
            var tail = Path()
            tail.move(to: CGPoint(x: n.x + 14 * s, y: n.y))
            tail.addLine(to: CGPoint(x: n.x + 22 * s, y: n.y + 22 * s))
            c.stroke(tail, with: .color(item.main), style: StrokeStyle(lineWidth: 8 * s, lineCap: .round))
        case "kitten.bowtie":
            var tie = Path()
            tie.move(to: n)
            tie.addLine(to: CGPoint(x: n.x - 12 * s, y: n.y - 7 * s))
            tie.addLine(to: CGPoint(x: n.x - 12 * s, y: n.y + 7 * s))
            tie.closeSubpath()
            tie.move(to: n)
            tie.addLine(to: CGPoint(x: n.x + 12 * s, y: n.y - 7 * s))
            tie.addLine(to: CGPoint(x: n.x + 12 * s, y: n.y + 7 * s))
            tie.closeSubpath()
            c.fill(tie, with: .color(item.main))
            circle(c, n.x, n.y, 3.5 * s, item.accent)
        case "kitten.crown":
            var crown = Path()
            crown.move(to: CGPoint(x: h.x - 18 * s, y: h.y + 6 * s))
            crown.addLine(to: CGPoint(x: h.x - 20 * s, y: h.y - 12 * s))
            crown.addLine(to: CGPoint(x: h.x - 9 * s, y: h.y - 3 * s))
            crown.addLine(to: CGPoint(x: h.x, y: h.y - 16 * s))
            crown.addLine(to: CGPoint(x: h.x + 9 * s, y: h.y - 3 * s))
            crown.addLine(to: CGPoint(x: h.x + 20 * s, y: h.y - 12 * s))
            crown.addLine(to: CGPoint(x: h.x + 18 * s, y: h.y + 6 * s))
            crown.closeSubpath()
            c.fill(crown, with: .color(item.main))
            c.stroke(crown, with: .color(item.accent), style: StrokeStyle(lineWidth: 2 * s, dash: [3 * s, 2 * s]))
            circle(c, h.x, h.y - 2 * s, 2.5 * s, item.accent)
        case "kitten.cap":
            // A checked detective cap with a peak front and back and a bow on top (1.3).
            ellipse(c, h.x - 21 * s, h.y + 5 * s, 9 * s, 3.5 * s, item.accent)
            ellipse(c, h.x + 21 * s, h.y + 5 * s, 9 * s, 3.5 * s, item.accent)
            var dome = Path()
            dome.move(to: CGPoint(x: h.x - 19 * s, y: h.y + 6 * s))
            dome.addCurve(to: CGPoint(x: h.x + 19 * s, y: h.y + 6 * s),
                          control1: CGPoint(x: h.x - 19 * s, y: h.y - 20 * s),
                          control2: CGPoint(x: h.x + 19 * s, y: h.y - 20 * s))
            dome.closeSubpath()
            c.fill(dome, with: .color(item.main))
            var checks = Path()
            for k in [-9.0, 0.0, 9.0] {
                let x = h.x + CGFloat(k) * s
                checks.move(to: CGPoint(x: x, y: h.y + 6 * s))
                checks.addLine(to: CGPoint(x: x, y: h.y - 12 * s))
            }
            checks.move(to: CGPoint(x: h.x - 19 * s, y: h.y - 2 * s))
            checks.addLine(to: CGPoint(x: h.x + 19 * s, y: h.y - 2 * s))
            var clipped = c
            clipped.clip(to: dome)
            clipped.stroke(checks, with: .color(item.accent.opacity(0.75)), lineWidth: 1.6 * s)
            c.stroke(dome, with: .color(item.accent), lineWidth: 1.8 * s)
            circle(c, h.x - 3.5 * s, h.y - 13 * s, 3 * s, item.accent)
            circle(c, h.x + 3.5 * s, h.y - 13 * s, 3 * s, item.accent)
        default:
            break
        }
    }

    /// A board button in a set's colours (the number's ink keeps it readable).
    static func buttonInk(for item: SewingItem?) -> Color {
        guard let item else { return Theme.buttonText }
        return item.isLight ? Theme.buttonText : .white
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
    static func purl(mood: PurlMood = .normal, yarn: Yarn = .terracotta, needle: SewingItem? = nil) -> ArtView {
        ArtView(box: CGSize(width: 220, height: 170)) { Art.purl($0, mood: mood, yarn: yarn, needle: needle) }
    }
    static func purlPeek(yarn: Yarn = .terracotta, needle: SewingItem? = nil) -> ArtView {
        ArtView(box: CGSize(width: 74, height: 60)) { Art.purlPeek($0, yarn: yarn, needle: needle) }
    }
    static func purlHappy(yarn: Yarn = .terracotta, needle: SewingItem? = nil) -> ArtView {
        ArtView(box: CGSize(width: 96, height: 72)) { Art.purlHappy($0, yarn: yarn, needle: needle) }
    }
    static func nine() -> ArtView {
        ArtView(box: CGSize(width: 170, height: 170)) { Art.nine($0) }
    }
    static func kitten(asleep: Bool = false, withYarn: Bool = true, accessory: SewingItem? = nil) -> ArtView {
        ArtView(box: CGSize(width: 170, height: 170)) { Art.kitten($0, asleep: asleep, withYarn: withYarn, accessory: accessory) }
    }
    static func kittenPeek(accessory: SewingItem? = nil) -> ArtView {
        ArtView(box: CGSize(width: 96, height: 74)) { Art.kittenPeek($0, accessory: accessory) }
    }
}

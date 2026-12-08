import SwiftUI

/// Wordless memories that open when a chapter quilt is finished: three
/// polaroid frames per chapter, drawn in a 340 x 340 box.
enum Memories {
    static let framesPerChapter = 3

    static func has(_ chapter: Chapter) -> Bool {
        (1...6).contains(chapter.number)
    }

    static let captions: [Int: [String]] = [
        1: ["The double teapot steams on Nine's stove.",
            "Ada has tea and simit at the kitchen table.",
            "Nine and Ada laugh while Düğüm naps under the table."],
        2: ["A striped umbrella on a summer beach.",
            "Ada builds a sandcastle while Grandpa rests in the shade.",
            "Ice cream at sunset, gulls over the water."],
        3: ["Grandpa's little boat waits by the hills.",
            "Grandpa and Ada fish together; a fish leaps.",
            "The boat comes home under the moon with a lantern and a basket of fish."],
        4: ["The first snow falls past Nine's window; Düğüm watches.",
            "Ada and Grandpa build a snowman in the garden.",
            "Nine has knitted Ada a scarf; Düğüm gets one too."],
        5: ["Morning at Auntie's bakery; the first loaves are in the window.",
            "Auntie takes fresh bread out of the oven while Ada watches.",
            "Ada and Auntie bake cookies shaped like buttons."],
        6: ["Lights and bunting go up in the garden for the wedding.",
            "Auntie marries under a rose arch; Ada scatters petals.",
            "Nine and Grandpa dance under the lights; Düğüm wears a bow tie."],
    ]

    static func draw(_ c: GraphicsContext, chapter: Int, frame: Int, t: Double) {
        switch (chapter, frame) {
        case (1, 0): kitchenStove(c, t)
        case (1, 1): kitchenTable(c, t)
        case (1, 2): kitchenLaugh(c, t)
        case (2, 0): beach(c, t)
        case (2, 1): sandcastle(c, t)
        case (2, 2): sunset(c, t)
        case (3, 0): harbour(c, t)
        case (3, 1): fishing(c, t)
        case (3, 2): homecoming(c, t)
        case (4, 0): snowWindow(c, t)
        case (4, 1): snowman(c, t)
        case (4, 2): scarf(c, t)
        case (5, 0): bakeryFront(c, t)
        case (5, 1): bakeryOven(c, t)
        case (5, 2): bakeryCookies(c, t)
        case (6, 0): weddingGarden(c, t)
        case (6, 1): weddingArch(c, t)
        default: weddingDance(c, t)
        }
    }

    // MARK: Chapter 1 · Nine's kitchen

    private static func kitchenWall(_ c: GraphicsContext) {
        c.fill(Path(CGRect(x: 0, y: 0, width: 340, height: 340)), with: .color(Color(hex: 0xF3E6D3)))
        // Tiles behind the counter.
        for row in 0..<3 {
            for col in 0..<17 {
                let tile = CGRect(x: CGFloat(col) * 20, y: 150 + CGFloat(row) * 20, width: 19, height: 19)
                let teal = (row + col) % 2 == 0
                c.fill(Path(tile), with: .color(teal ? Color(hex: 0x7FB3A6) : Color(hex: 0xFFF8EC)))
            }
        }
        c.fill(Path(CGRect(x: 0, y: 210, width: 340, height: 130)), with: .color(Color(hex: 0xA97452)))
        c.fill(Path(CGRect(x: 0, y: 206, width: 340, height: 12)), with: .color(Theme.wood))
    }

    private static func window(_ c: GraphicsContext, _ rect: CGRect, view: ((GraphicsContext) -> Void)? = nil) {
        c.fill(Path(rect), with: .color(Color(hex: 0xBFDCEB)))
        if let view {
            var outside = c
            outside.clip(to: Path(rect))
            view(outside)
        }
        c.stroke(Path(rect), with: .color(.white), lineWidth: 6)
        c.stroke(Path { p in
            p.move(to: CGPoint(x: rect.midX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        }, with: .color(.white), lineWidth: 4)
        // Scalloped curtain.
        var curtain = Path()
        curtain.move(to: CGPoint(x: rect.minX - 4, y: rect.minY - 4))
        curtain.addLine(to: CGPoint(x: rect.maxX + 4, y: rect.minY - 4))
        curtain.addLine(to: CGPoint(x: rect.maxX + 4, y: rect.minY + 16))
        let scallops = 4
        let w = (rect.width + 8) / CGFloat(scallops)
        for i in 0..<scallops {
            let x0 = rect.maxX + 4 - CGFloat(i) * w
            curtain.addQuadCurve(to: CGPoint(x: x0 - w, y: rect.minY + 16), control: CGPoint(x: x0 - w / 2, y: rect.minY + 30))
        }
        curtain.closeSubpath()
        c.fill(curtain, with: .color(Theme.rose))
    }

    private static func teaGlass(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ k: CGFloat = 1) {
        // Tulip glass on a saucer.
        let g = Art.place(c, x, y, k)
        Art.ellipse(g, 0, 34, 20, 5, Color(hex: 0xE8E2D6))
        Art.fill(g, "M-10 0c-4 8-2 14 3 18c-5 4-6 10-4 14h22c2-4 1-10-4-14c5-4 7-10 3-18z", Color(hex: 0xC0602A))
        Art.stroke(g, "M-10 0c-4 8-2 14 3 18c-5 4-6 10-4 14h22c2-4 1-10-4-14c5-4 7-10 3-18z", .white.opacity(0.7), 1.5)
        Art.stroke(g, "M-5 6c-2 5-1 9 1 11", .white.opacity(0.6), 1.5)
    }

    private static func steam(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ t: Double) {
        for i in 0..<3 {
            let rise = CGFloat((t * 1.5 + Double(i) * 0.33).truncatingRemainder(dividingBy: 1))
            let g = Art.place(c, x + CGFloat(i - 1) * 12, y - rise * 30, 1)
            var w = g
            w.opacity = Double(1 - rise) * 0.8
            Art.stroke(w, "M0 0c-6-6 6-10 0-16s6-10 0-16", .white, 3)
        }
    }

    static func kitchenStove(_ c: GraphicsContext, _ t: Double) {
        kitchenWall(c)
        window(c, CGRect(x: 30, y: 40, width: 110, height: 86))
        // Shelf with tea glasses.
        c.fill(Path(CGRect(x: 196, y: 70, width: 124, height: 6)), with: .color(Theme.wood))
        for i in 0..<3 { teaGlass(c, 220 + CGFloat(i) * 36, 32, 0.9) }
        // Stove and the double teapot (çaydanlık).
        c.fill(Path(roundedRect: CGRect(x: 180, y: 196, width: 130, height: 12), cornerRadius: 3), with: .color(Color(hex: 0x3B3B3B)))
        Art.fill(c, "M206 196c-6-30 4-52 44-52s50 22 44 52z", Color(hex: 0xB8C0C8))
        Art.stroke(c, "M206 196c-6-30 4-52 44-52s50 22 44 52z", Color(hex: 0x7D868F), 3)
        Art.stroke(c, "M294 176c12-4 18-14 16-22", Color(hex: 0x7D868F), 5)
        Art.fill(c, "M226 146c-4-22 4-36 24-36s28 14 24 36z", Theme.yarn)
        Art.stroke(c, "M226 146c-4-22 4-36 24-36s28 14 24 36z", Theme.yarnDark, 3)
        Art.stroke(c, "M274 134c10-2 14-10 14-18", Theme.yarnDark, 4)
        Art.ellipse(c, 250, 110, 16, 4, Theme.yarnDark)
        Art.circle(c, 250, 104, 4, Theme.yarnDark)
        steam(c, 250, 96, t)
        // Little blue flames.
        for i in 0..<5 {
            Art.fill(c, "M\(206 + i * 22) 196q4-10 8 0z", Color(hex: 0x5B7DB1))
        }
    }

    static func kitchenTable(_ c: GraphicsContext, _ t: Double) {
        c.fill(Path(CGRect(x: 0, y: 0, width: 340, height: 340)), with: .color(Color(hex: 0xF3E6D3)))
        window(c, CGRect(x: 120, y: 30, width: 100, height: 76))
        Art.ada(Art.place(c, 6, 96, 0.92))
        Art.nine(Art.place(c, 176, 80, 0.95))
        // Gingham tablecloth.
        let cloth = CGRect(x: 0, y: 228, width: 340, height: 112)
        c.fill(Path(cloth), with: .color(.white))
        for row in 0..<6 {
            for col in 0..<17 where (row + col) % 2 == 0 {
                c.fill(Path(CGRect(x: CGFloat(col) * 20, y: 228 + CGFloat(row) * 20, width: 20, height: 20)),
                       with: .color(Theme.rose.opacity(0.55)))
            }
        }
        // Simit on a plate, tea glasses.
        Art.ellipse(c, 170, 232, 46, 13, Color(hex: 0xFFF8EC))
        let simit = Path(ellipseIn: CGRect(x: 142, y: 218, width: 56, height: 22))
        c.stroke(simit, with: .color(Color(hex: 0xB5703A)), lineWidth: 11)
        for i in 0..<10 {
            let a = Double(i) / 10 * 2 * .pi
            Art.circle(c, 170 + CGFloat(cos(a)) * 28, 229 + CGFloat(sin(a)) * 11, 1.4, Color(hex: 0xF6E7C1))
        }
        teaGlass(c, 92, 196, 1)
        teaGlass(c, 252, 196, 1)
        steam(c, 92, 190, t)
    }

    static func kitchenLaugh(_ c: GraphicsContext, _ t: Double) {
        c.fill(Path(CGRect(x: 0, y: 0, width: 340, height: 340)), with: .color(Color(hex: 0xF6E3D6)))
        Art.nine(Art.place(c, 150, 70, 1.15))
        Art.ada(Art.place(c, 10, 110, 1.0))
        // Hearts rising.
        for i in 0..<4 {
            let rise = CGFloat((t + Double(i) * 0.25).truncatingRemainder(dividingBy: 1))
            var h = Art.place(c, 60 + CGFloat(i) * 70, 120 - rise * 80, 0.8)
            h.opacity = Double(1 - rise)
            Art.fill(h, "M0 6c-8-10-20 0-10 10l10 9 10-9c10-10-2-20-10-10z", Theme.rose)
        }
        c.fill(Path(CGRect(x: 0, y: 290, width: 340, height: 50)), with: .color(Color(hex: 0xA97452)))
        Art.kitten(Art.place(c, 210, 236, 0.55), asleep: true, withYarn: true)
    }

    // MARK: Chapter 2 · Summer by the sea

    private static func seaside(_ c: GraphicsContext, _ t: Double, sky: (UInt32, UInt32), sea: UInt32) {
        c.fill(Path(CGRect(x: 0, y: 0, width: 340, height: 340)),
               with: .linearGradient(Gradient(colors: [Color(hex: sky.0), Color(hex: sky.1)]),
                                     startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: 180)))
        c.fill(Path(CGRect(x: 0, y: 170, width: 340, height: 70)), with: .color(Color(hex: sea)))
        let drift = CGFloat(t * 24)
        for row in 0..<3 {
            for i in -1..<5 {
                let x = CGFloat(i) * 80 + drift + CGFloat(row) * 26
                let y = 184 + CGFloat(row) * 18
                Art.stroke(c, "M\(Int(x)) \(Int(y))q10-6 20 0t20 0", .white.opacity(0.6), 2)
            }
        }
        c.fill(Path(CGRect(x: 0, y: 236, width: 340, height: 104)), with: .color(Color(hex: 0xF2D9A7)))
    }

    private static func umbrella(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat) {
        Art.stroke(c, "M\(Int(x)) \(Int(y))V\(Int(y) + 130)", Theme.wood, 4)
        for i in 0..<6 {
            let a0 = Double.pi + Double(i) * .pi / 6
            let a1 = a0 + .pi / 6
            var wedge = Path()
            wedge.move(to: CGPoint(x: x, y: y))
            wedge.addArc(center: CGPoint(x: x, y: y + 14), radius: 70, startAngle: .radians(a0), endAngle: .radians(a1), clockwise: false)
            wedge.closeSubpath()
            c.fill(wedge, with: .color(i % 2 == 0 ? Theme.yarn : Theme.thread))
        }
    }

    static func beach(_ c: GraphicsContext, _ t: Double) {
        seaside(c, t, sky: (0xBFE3F0, 0xEAF6FA), sea: 0x4E9CB8)
        Art.circle(c, 272, 66, 30, Color(hex: 0xF2C14E))
        umbrella(c, 120, 150)
        var towel = c
        towel.translateBy(x: 160, y: 270)
        towel.rotate(by: .degrees(-8))
        towel.fill(Path(CGRect(x: -60, y: -20, width: 120, height: 44)), with: .color(Theme.rose))
        for i in 0..<4 {
            towel.fill(Path(CGRect(x: -60 + CGFloat(i) * 32, y: -20, width: 10, height: 44)), with: .color(.white.opacity(0.7)))
        }
        // Bucket and spade.
        Art.fill(c, "M250 262h30l-4 34h-22z", Theme.yarn)
        Art.stroke(c, "M252 262c4-16 22-16 26 0", Theme.yarnDark, 3)
        Art.stroke(c, "M296 300l20-34", Theme.wood, 4)
    }

    static func sandcastle(_ c: GraphicsContext, _ t: Double) {
        seaside(c, t, sky: (0xBFE3F0, 0xEAF6FA), sea: 0x4E9CB8)
        umbrella(c, 262, 120)
        Art.dede(Art.place(c, 196, 140, 0.78))
        Art.ada(Art.place(c, -6, 150, 0.8))
        // Sandcastle that rises as Ada pats it.
        let rise = CGFloat(min(1, t * 1.3))
        var castle = Art.place(c, 0, 0, 1)
        castle.clip(to: Path(CGRect(x: 0, y: 300 - 90 * rise, width: 340, height: 120)))
        Art.fill(castle, "M120 300v-40h14v-14h12v14h22v-26h14v26h22v-14h12v14h14v40z", Color(hex: 0xE2B97A))
        Art.fill(castle, "M168 234v-24", Theme.ink)
        Art.stroke(castle, "M175 220V196", Theme.wood, 2)
        Art.fill(castle, "M175 196l18 6-18 6z", Theme.yarn)
        Art.fill(c, "M104 290h24l-3 26h-18z", Theme.sewn)
    }

    static func sunset(_ c: GraphicsContext, _ t: Double) {
        seaside(c, t, sky: (0xF4A261, 0xF6D27A), sea: 0x2F6F8F)
        var sun = c
        sun.clip(to: Path(CGRect(x: 0, y: 0, width: 340, height: 172)))
        Art.circle(sun, 170, 176 - CGFloat(t) * 10, 52, Color(hex: 0xF9E08B))
        for i in 0..<4 {
            Art.stroke(c, "M\(140 + i * 6) \(186 + i * 12)h\(60 - i * 12)", Color(hex: 0xF9E08B).opacity(0.7), 3)
        }
        for (x, y) in [(60.0, 70.0), (100.0, 96.0), (250.0, 60.0)] {
            Art.stroke(c, "M\(Int(x)) \(Int(y))q8-8 16 0q8-8 16 0", Theme.ink.opacity(0.7), 2.2)
        }
        Art.nine(Art.place(c, 160, 150, 0.9))
        Art.ada(Art.place(c, 30, 176, 0.8))
        // Ice cream cones.
        for (x, y) in [(150.0, 250.0), (246.0, 226.0)] {
            let k = Art.place(c, CGFloat(x), CGFloat(y), 1)
            Art.fill(k, "M-9 0h18l-9 26z", Theme.button)
            Art.circle(k, 0, -4, 10, Color(hex: 0xF4B6C2))
            Art.circle(k, 0, -14, 8, Color(hex: 0xFFF3D6))
        }
    }

    // MARK: Chapter 3 · Grandpa's boat

    private static func hills(_ c: GraphicsContext) {
        Art.fill(c, "M0 200c40-40 90-50 140-30s90 10 130-20 60-10 70 0v60H0z", Color(hex: 0x9DB4A0))
        let houses: [(CGFloat, CGFloat, UInt32)] = [(40, 176, 0xE07A5F), (70, 170, 0xF2CC8F), (196, 168, 0xFFF8EC), (226, 160, 0xD98C8C), (292, 160, 0xF2CC8F)]
        for (x, y, color) in houses {
            c.fill(Path(CGRect(x: x, y: y, width: 18, height: 16)), with: .color(Color(hex: color)))
            Art.fill(c, "M\(Int(x) - 2) \(Int(y))l11-9 11 9z", Theme.yarnDark)
        }
    }

    private static func boat(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ k: CGFloat, lantern: Bool = false) {
        let b = Art.place(c, x, y, k)
        Art.fill(b, "M0 0h180c-10 30-40 44-90 44S10 30 0 0z", Color(hex: 0xF5F0E6))
        Art.stroke(b, "M6 12h168", Theme.sewn, 6)
        Art.stroke(b, "M0 0h180", Theme.yarn, 5)
        if lantern {
            for r in stride(from: 40.0, through: 10.0, by: -10.0) {
                Art.circle(b, 150, -22, CGFloat(r), Theme.button.opacity(0.18))
            }
            Art.stroke(b, "M150 0V-14", Theme.wood, 3)
            c.fill(Path(roundedRect: CGRect(x: x + (144 * k), y: y - 34 * k, width: 12 * k, height: 16 * k), cornerRadius: 3), with: .color(Theme.button))
        }
    }

    private static func fish(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ angle: Double, _ color: Color) {
        var f = c
        f.translateBy(x: x, y: y)
        f.rotate(by: .radians(angle))
        Art.fill(f, "M-15 0c8-8 22-8 30 0c-8 8-22 8-30 0zM15 0l10-7v14z", color)
        Art.circle(f, -8, -1, 1.6, Theme.ink)
    }

    static func harbour(_ c: GraphicsContext, _ t: Double) {
        c.fill(Path(CGRect(x: 0, y: 0, width: 340, height: 340)), with: .color(Color(hex: 0xCFE3EE)))
        Art.circle(c, 70, 64, 24, Color(hex: 0xF9E08B))
        hills(c)
        c.fill(Path(CGRect(x: 0, y: 200, width: 340, height: 140)), with: .color(Color(hex: 0x3D7EA6)))
        for i in 0..<6 {
            Art.stroke(c, "M\(i * 60 + 10) \(230 + (i % 2) * 30)q10-6 20 0t20 0", .white.opacity(0.5), 2)
        }
        let bob = CGFloat(sin(t * .pi * 2) * 4)
        boat(c, 80, 238 + bob, 1)
        Art.stroke(c, "M170 238V\(Int(170 + bob))", Theme.wood, 4)
    }

    static func fishing(_ c: GraphicsContext, _ t: Double) {
        c.fill(Path(CGRect(x: 0, y: 0, width: 340, height: 340)), with: .color(Color(hex: 0xCFE3EE)))
        hills(c)
        c.fill(Path(CGRect(x: 0, y: 220, width: 340, height: 120)), with: .color(Color(hex: 0x3D7EA6)))
        Art.dede(Art.place(c, 40, 120, 0.8))
        Art.ada(Art.place(c, 150, 150, 0.62))
        boat(c, 20, 236, 1.5)
        // Rod and line.
        Art.stroke(c, "M118 190L270 110", Theme.wood, 4)
        Art.stroke(c, "M270 110L300 250", Theme.ink.opacity(0.5), 1.2)
        // A fish leaps in an arc.
        let a = t * .pi
        fish(c, 230 + CGFloat(cos(a)) * -40, 262 - CGFloat(sin(a)) * 60, -cos(a) * 0.8, Color(hex: 0xB8C0C8))
    }

    static func homecoming(_ c: GraphicsContext, _ t: Double) {
        c.fill(Path(CGRect(x: 0, y: 0, width: 340, height: 340)), with: .color(Theme.night))
        for (x, y) in [(40.0, 40.0), (90.0, 80.0), (150.0, 30.0), (200.0, 90.0), (310.0, 120.0), (30.0, 130.0)] {
            var s = c
            s.opacity = 0.5 + 0.5 * abs(sin(t * .pi * 2 + x))
            Art.circle(s, CGFloat(x), CGFloat(y), 1.8, Theme.thread)
        }
        Art.circle(c, 262, 70, 26, Color(hex: 0xFFF3D6))
        Art.circle(c, 272, 62, 5, Color(hex: 0xE9DCC6))
        Art.fill(c, "M0 210c40-30 90-40 140-24s90 8 130-16 60-8 70 0v40H0z", Color(hex: 0x2A3557))
        c.fill(Path(CGRect(x: 0, y: 214, width: 340, height: 126)), with: .color(Color(hex: 0x24406A)))
        for i in 0..<5 {
            Art.stroke(c, "M\(240 + (i % 2) * 8) \(226 + i * 14)h\(44 - i * 6)", Color(hex: 0xFFF3D6).opacity(0.5), 2)
        }
        let drift = CGFloat(t * 30)
        boat(c, 20 + drift, 250, 1, lantern: true)
        // Basket of fish.
        Art.fill(c, "M\(Int(70 + drift)) 250h46l-6 -22h-34z", Theme.wood)
        fish(c, 86 + drift, 226, -0.3, Color(hex: 0xB8C0C8))
        fish(c, 100 + drift, 222, 0.4, Color(hex: 0x9AA3AD))
    }

    // MARK: Chapter 4 · First snow

    private static let snowBlue = Color(hex: 0x5B7DB1)
    private static let snowWhite = Color(hex: 0xF7FAFC)
    private static let snowShade = Color(hex: 0xDCE5EE)

    /// Flakes drifting down through `rect`; `t` runs 0 → 1 over a frame.
    private static func snowfall(_ c: GraphicsContext, _ t: Double, in rect: CGRect, count: Int = 28) {
        var s = c
        s.clip(to: Path(rect))
        for i in 0..<count {
            let seed = Double(i) * 0.618_034
            let x = rect.minX + CGFloat(seed.truncatingRemainder(dividingBy: 1)) * rect.width
            let fall = (seed * 3.7 + t * 0.35).truncatingRemainder(dividingBy: 1)
            let y = rect.minY - 6 + CGFloat(fall) * (rect.height + 12)
            let sway = CGFloat(sin((t + seed) * .pi * 2)) * 5
            Art.circle(s, x + sway, y, i % 3 == 0 ? 3.2 : 2.2, .white.opacity(0.92))
        }
    }

    /// Snowy rooftops behind a pale winter sky.
    private static func snowyTown(_ c: GraphicsContext, ground: CGFloat) {
        c.fill(Path(CGRect(x: 0, y: 0, width: 340, height: ground)),
               with: .linearGradient(Gradient(colors: [Color(hex: 0x8FA9C9), Color(hex: 0xD6E0EA)]),
                                     startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: ground)))
        let houses: [(CGFloat, CGFloat, UInt32)] = [(24, 34, 0xC8553D), (72, 26, 0x2F4B7C), (128, 40, 0xB07BAC),
                                                     (190, 30, 0x9DB4A0), (238, 44, 0xC8553D), (296, 28, 0x2F4B7C)]
        for (x, h, color) in houses {
            c.fill(Path(CGRect(x: x, y: ground - h, width: 34, height: h)), with: .color(Color(hex: color)))
            c.fill(Path(CGRect(x: x + 12, y: ground - h + 10, width: 10, height: 10)), with: .color(Color(hex: 0xF9E08B)))
            Art.fill(c, "M\(Int(x) - 4) \(Int(ground - h))l21-14 21 14z", snowWhite)
        }
        c.fill(Path(CGRect(x: 0, y: ground, width: 340, height: 340 - ground)), with: .color(snowWhite))
    }

    static func snowWindow(_ c: GraphicsContext, _ t: Double) {
        c.fill(Path(CGRect(x: 0, y: 0, width: 340, height: 340)), with: .color(Color(hex: 0xF3E6D3)))
        let pane = CGRect(x: 44, y: 40, width: 252, height: 182)
        window(c, pane) { outside in
            snowyTown(outside, ground: 190)
            snowfall(outside, t, in: pane, count: 34)
            // Snow piling up on the outer ledge.
            let pile = 6 + CGFloat(t) * 8
            Art.fill(outside, "M44 222v-\(Int(pile))c40-6 80 4 126-2s90-4 126 2v\(Int(pile))z", snowWhite)
        }
        // Sill, radiator and a glass of tea.
        c.fill(Path(roundedRect: CGRect(x: 30, y: 222, width: 280, height: 14), cornerRadius: 3), with: .color(Theme.wood))
        c.fill(Path(roundedRect: CGRect(x: 70, y: 262, width: 200, height: 58), cornerRadius: 8), with: .color(Color(hex: 0xE8E2D6)))
        for i in 0..<9 {
            Art.stroke(c, "M\(84 + i * 21) 270v42", Color(hex: 0xC9C1B2), 4)
        }
        teaGlass(c, 86, 186, 0.9)
        steam(c, 86, 180, t)
        // Düğüm on the sill, watching the flakes.
        Art.kitten(Art.place(c, 168, 112, 0.7), withYarn: false)
    }

    static func snowman(_ c: GraphicsContext, _ t: Double) {
        snowyTown(c, ground: 214)
        Art.dede(Art.place(c, 204, 110, 0.78))
        Art.ada(Art.place(c, -6, 146, 0.72))
        // Snowdrift in front hides where the figures stand.
        Art.fill(c, "M0 254c50-12 110-14 170-6s120 8 170-4v96H0z", snowWhite)
        Art.stroke(c, "M0 254c50-12 110-14 170-6s120 8 170-4", snowShade, 3)
        // The snowman; its head settles into place as the frame plays.
        let headY = 166 - CGFloat(1 - t) * 34
        let balls: [(CGFloat, CGFloat)] = [(262, 38), (206, 28), (headY, 20)]
        for (y, r) in balls {
            let ball = Path(ellipseIn: CGRect(x: 172 - r, y: y - r, width: 2 * r, height: 2 * r))
            c.fill(ball, with: .color(snowWhite))
            c.stroke(ball, with: .color(Color(hex: 0xB9C9DA)), lineWidth: 2.5)
        }
        Art.stroke(c, "M146 276c12 16 36 18 52 6", snowShade, 5)
        for y in [196.0, 210.0, 224.0] {
            Art.circle(c, 172, CGFloat(y), 3, Theme.ink)
        }
        Art.circle(c, 165, headY - 4, 2.6, Theme.ink)
        Art.circle(c, 179, headY - 4, 2.6, Theme.ink)
        Art.fill(c, "M172 \(Int(headY))l16 4-16 4z", Color(hex: 0xE07A3F))
        // Knitted hat in the chapter's red.
        Art.fill(c, "M154 \(Int(headY) - 10)c0-16 36-16 36 0z", Color(hex: 0xC8553D))
        Art.circle(c, 172, headY - 26, 5, Color(hex: 0xF2CC8F))
        // Stick arms.
        Art.stroke(c, "M146 204l-30-16M134 197l-6-10", Theme.wood, 3.5)
        Art.stroke(c, "M198 204l28-18M214 196l8-8", Theme.wood, 3.5)
        snowfall(c, t, in: CGRect(x: 0, y: 0, width: 340, height: 340))
    }

    static func scarf(_ c: GraphicsContext, _ t: Double) {
        c.fill(Path(CGRect(x: 0, y: 0, width: 340, height: 340)), with: .color(Color(hex: 0xF6E3D6)))
        let pane = CGRect(x: 226, y: 30, width: 88, height: 70)
        window(c, pane) { outside in
            outside.fill(Path(pane), with: .color(Color(hex: 0xB9C9DA)))
            snowfall(outside, t, in: pane, count: 12)
        }
        Art.nine(Art.place(c, 132, 70, 1.02))
        // Ada in the new scarf, the same blue as Düğüm's.
        let ada = Art.place(c, 8, 106, 0.96)
        Art.ada(ada)
        var band = Path()
        band.move(to: CGPoint(x: 58, y: 116))
        band.addQuadCurve(to: CGPoint(x: 112, y: 116), control: CGPoint(x: 85, y: 134))
        ada.stroke(band, with: .color(snowBlue), style: StrokeStyle(lineWidth: 14, lineCap: .round))
        ada.stroke(band, with: .color(Color(hex: 0xE9F0F7)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [5, 6]))
        Art.fill(ada, "M96 122l6 36h14l-6-38z", snowBlue)
        Art.stroke(ada, "M101 132h11M103 142h11", Color(hex: 0xE9F0F7), 2.5)
        Art.stroke(ada, "M103 158v6M109 158v6M115 158v6", snowBlue, 2.5)
        // Table, the ball the scarf came from, tea.
        c.fill(Path(CGRect(x: 0, y: 270, width: 340, height: 70)), with: .color(Color(hex: 0xA97452)))
        c.fill(Path(CGRect(x: 0, y: 266, width: 340, height: 10)), with: .color(Theme.wood))
        Art.circle(c, 142, 252, 16, snowBlue)
        Art.stroke(c, "M130 244c8 4 16 4 24-4M128 256c10 4 20 2 28-8", Color(hex: 0x8FA9C9), 2.5)
        Art.stroke(c, "M124 230l30 34M160 230l-30 34", Theme.needle, 3)
        Art.stroke(c, "M126 254c-12 4-18-6-14-16", snowBlue, 3)
        teaGlass(c, 196, 228, 0.95)
        steam(c, 196, 222, t)
        Art.kitten(Art.place(c, 228, 186, 0.52), withYarn: false, accessory: SewingBox.find("kitten.scarf"))
    }

    // MARK: Chapter 5 · Auntie's bakery

    private static let crust = Color(hex: 0xC98A4B)
    private static let crumb = Color(hex: 0xE8C07D)
    private static let dough = Color(hex: 0x8C5A3C)

    /// Ada's aunt, Nine's daughter: a baker in an apron, or a bride.
    private static func auntie(_ c: GraphicsContext, bride: Bool = false) {
        let skin = Color(hex: 0xE9B98F)
        let hair = Color(hex: 0x3B2A20)
        let white = Color(hex: 0xFBF7F0)
        if bride {
            var veil = c
            veil.opacity = 0.7
            Art.fill(veil, "M58 46c-30 30-36 90-30 124h114c6-34 0-94-30-124z", white)
            Art.fill(c, "M34 170c6-40 26-58 51-58s45 18 51 58z", white)
            Art.stroke(c, "M62 122q23 14 46 0", Color(hex: 0xE89F8C), 3)
        } else {
            Art.fill(c, "M34 170c6-40 26-58 51-58s45 18 51 58z", Color(hex: 0x7E9F7A))
            Art.fill(c, "M62 124h46l6 46H56z", Color(hex: 0xFFF3D6))
            Art.stroke(c, "M66 124c0-10 38-10 38 0", Color(hex: 0xFFF3D6), 3)
        }
        Art.circle(c, 85, 40, 15, hair)
        Art.circle(c, 85, 80, 32, skin)
        Art.fill(c, "M53 82c-4-28 12-44 32-44s36 16 32 44c-6-14-18-22-32-22s-26 8-32 22z", hair)
        Art.circle(c, 74, 86, 3, Theme.ink)
        Art.circle(c, 96, 86, 3, Theme.ink)
        Art.stroke(c, "M76 98q9 8 18 0", Theme.yarnDark, 2.6)
        Art.circle(c, 64, 94, 4.5, Theme.rose.opacity(0.45))
        Art.circle(c, 106, 94, 4.5, Theme.rose.opacity(0.45))
        if bride {
            for i in 0..<7 {
                Art.circle(c, 58 + CGFloat(i) * 9, 50 + abs(CGFloat(i) - 3) * 2, 4.5,
                           i % 2 == 0 ? Color(hex: 0xC46A7E) : Color(hex: 0xE9C46A))
            }
        } else {
            Art.circle(c, 104, 82, 3.2, .white.opacity(0.85)) // a dab of flour
        }
    }

    private static func groom(_ c: GraphicsContext) {
        Art.fill(c, "M30 170c4-40 26-60 55-60s51 20 55 60z", Color(hex: 0x3D405B))
        Art.fill(c, "M72 112l13 30 13-30z", .white)
        Art.fill(c, "M80 118l5 5 5-5-5 16z", Color(hex: 0xC46A7E))
        Art.circle(c, 85, 80, 31, Color(hex: 0xD9A27A))
        Art.fill(c, "M54 76c-2-24 14-38 31-38s33 14 31 38c-6-10-18-16-31-16s-25 6-31 16z", Color(hex: 0x2B2B2B))
        Art.stroke(c, "M70 86q5-4 10 0M90 86q5-4 10 0", Theme.ink, 2.4)
        Art.stroke(c, "M76 98q9 8 18 0", Theme.yarnDark, 2.6)
        Art.circle(c, 64, 94, 4.5, Theme.rose.opacity(0.4))
        Art.circle(c, 106, 94, 4.5, Theme.rose.opacity(0.4))
        Art.circle(c, 62, 130, 4.5, Color(hex: 0xC46A7E))
    }

    private static func loaf(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ k: CGFloat = 1) {
        let g = Art.place(c, x, y, k)
        Art.ellipse(g, 0, 0, 22, 13, crust)
        Art.ellipse(g, 0, -3, 17, 8, Color(hex: 0xD9A15E))
        Art.stroke(g, "M-10 -2l6 -7M-2 -2l6 -7M6 -2l6 -7", Color(hex: 0xF2D3A0), 2)
    }

    /// A biscuit with four holes, like the chapter's "Cookie" button set.
    private static func buttonCookie(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        Art.circle(c, x, y, r, crumb)
        c.stroke(Path(ellipseIn: CGRect(x: x - r + 2.5, y: y - r + 2.5, width: 2 * r - 5, height: 2 * r - 5)),
                 with: .color(Color(hex: 0xB5835A)), lineWidth: 2)
        let d = r * 0.26
        for (dx, dy) in [(-d, -d), (d, -d), (-d, d), (d, d)] {
            Art.circle(c, x + dx, y + dy, r * 0.12, dough)
        }
    }

    static func bakeryFront(_ c: GraphicsContext, _ t: Double) {
        c.fill(Path(CGRect(x: 0, y: 0, width: 340, height: 300)),
               with: .linearGradient(Gradient(colors: [Color(hex: 0xF9DDB8), Color(hex: 0xFFF3E0)]),
                                     startPoint: .zero, endPoint: CGPoint(x: 0, y: 300)))
        // Chimney smoke rising.
        c.fill(Path(CGRect(x: 250, y: 30, width: 24, height: 44)), with: .color(Color(hex: 0x8C5A3C)))
        for i in 0..<4 {
            let rise = CGFloat((Double(i) * 0.25 + t * 0.4).truncatingRemainder(dividingBy: 1))
            var puff = c
            puff.opacity = Double(0.6 - rise * 0.5)
            Art.circle(puff, 262 + rise * 22, 24 - rise * 40, 8 + rise * 8, Color(hex: 0xE5DCCF))
        }
        // Shop front, sign with a loaf, striped awning.
        c.fill(Path(CGRect(x: 28, y: 70, width: 284, height: 230)), with: .color(Color(hex: 0xF2D9A7)))
        c.fill(Path(roundedRect: CGRect(x: 90, y: 80, width: 160, height: 34), cornerRadius: 6), with: .color(Theme.wood))
        loaf(c, 170, 98, 0.8)
        for i in 0..<9 {
            let x = 36 + CGFloat(i) * 30
            Art.fill(c, "M\(Int(x)) 124h30v26c0 8-30 8-30 0z", i % 2 == 0 ? Color(hex: 0xC8553D) : Color(hex: 0xFFF3E0))
        }
        // Window with loaves on two shelves.
        c.fill(Path(CGRect(x: 48, y: 164, width: 152, height: 104)), with: .color(Color(hex: 0xFFF8EC)))
        c.stroke(Path(CGRect(x: 48, y: 164, width: 152, height: 104)), with: .color(Theme.wood), lineWidth: 6)
        Art.stroke(c, "M51 214h146M51 262h146", Color(hex: 0xB5835A), 3)
        for (i, x) in [78.0, 124, 170].enumerated() {
            loaf(c, CGFloat(x), 202, i == 1 ? 0.9 : 0.8)
            loaf(c, CGFloat(x), 250, 0.8)
        }
        // Door with a little bell.
        c.fill(Path(CGRect(x: 226, y: 164, width: 66, height: 136)), with: .color(Theme.wood))
        c.fill(Path(CGRect(x: 236, y: 176, width: 46, height: 46)), with: .color(Color(hex: 0xFFF8EC)))
        Art.circle(c, 280, 240, 4, Theme.button)
        Art.fill(c, "M259 156c-6 0-8 6-8 12h16c0-6-2-12-8-12z", Theme.button)
        // Pavement and Düğüm by the door, nose up.
        c.fill(Path(CGRect(x: 0, y: 300, width: 340, height: 40)), with: .color(Color(hex: 0xD9C3A5)))
        Art.stroke(c, "M0 318h340M40 300v18M120 300v18M200 300v18M280 300v18M80 318v22M160 318v22M240 318v22M320 318v22",
                   Color(hex: 0xC4AC8C), 2)
        Art.kitten(Art.place(c, 196, 244, 0.38), withYarn: false)
    }

    static func bakeryOven(_ c: GraphicsContext, _ t: Double) {
        c.fill(Path(CGRect(x: 0, y: 0, width: 340, height: 340)), with: .color(Color(hex: 0xF3E1C6)))
        // Brick oven with a fire inside.
        Art.fill(c, "M150 276V176c0-58 150-58 150 0v100z", Color(hex: 0xB65A3F))
        Art.stroke(c, "M150 204h150M150 238h150M190 176v28M240 150v54M215 204v34M270 204v34M190 238v38M250 238v38",
                   Color(hex: 0x9A4530), 2)
        Art.fill(c, "M190 276v-42c0-32 64-32 64 0v42z", Color(hex: 0x2B1A14))
        let flicker = CGFloat(sin(t * .pi * 6)) * 3
        Art.ellipse(c, 222, 264, 24, 10 + flicker, Color(hex: 0xF2A33A))
        Art.ellipse(c, 222, 266, 13, 6, Color(hex: 0xF9D27A))
        // Auntie with the peel; the loaf slides out as the frame plays.
        auntie(Art.place(c, -14, 118, 0.92))
        Art.stroke(c, "M110 246L196 260", Theme.wood, 6)
        let out = CGFloat(t) * 24
        Art.ellipse(c, 210 - out, 262 + out * 0.1, 20, 6, Theme.wood)
        loaf(c, 210 - out, 254 + out * 0.1, 0.85)
        // Ada beside the oven, watching.
        Art.ada(Art.place(c, 262, 190, 0.5))
        // Counter with yesterday's loaves and a dusting of flour.
        c.fill(Path(CGRect(x: 0, y: 276, width: 340, height: 64)), with: .color(Color(hex: 0xA97452)))
        c.fill(Path(CGRect(x: 0, y: 272, width: 340, height: 10)), with: .color(Theme.wood))
        loaf(c, 60, 300, 1)
        loaf(c, 112, 306, 0.8)
        for i in 0..<10 {
            let seed = Double(i) * 0.618_034
            let x = 40 + CGFloat(seed.truncatingRemainder(dividingBy: 1)) * 140
            let y = 180 - CGFloat((seed * 3 + t * 0.3).truncatingRemainder(dividingBy: 1)) * 60
            Art.circle(c, x, y, 1.8, .white.opacity(0.8))
        }
    }

    static func bakeryCookies(_ c: GraphicsContext, _ t: Double) {
        c.fill(Path(CGRect(x: 0, y: 0, width: 340, height: 340)), with: .color(Color(hex: 0xF6E3D6)))
        window(c, CGRect(x: 30, y: 28, width: 96, height: 76))
        auntie(Art.place(c, 156, 84, 1.0))
        Art.ada(Art.place(c, 6, 104, 0.9))
        // Floury counter, rolling pin and a tray that fills with button cookies.
        c.fill(Path(CGRect(x: 0, y: 256, width: 340, height: 84)), with: .color(Color(hex: 0xE8D2B0)))
        c.fill(Path(CGRect(x: 0, y: 252, width: 340, height: 8)), with: .color(Theme.wood))
        Art.ellipse(c, 60, 292, 44, 14, .white.opacity(0.55))
        Art.stroke(c, "M14 312L98 288", Theme.wood, 12)
        Art.stroke(c, "M6 314L16 311M96 289L106 286", Color(hex: 0x8C5A3C), 5)
        c.fill(Path(roundedRect: CGRect(x: 124, y: 266, width: 176, height: 64), cornerRadius: 8), with: .color(Color(hex: 0xB8C0C8)))
        c.stroke(Path(roundedRect: CGRect(x: 124, y: 266, width: 176, height: 64), cornerRadius: 8),
                 with: .color(Color(hex: 0x7D868F)), lineWidth: 3)
        let shown = max(1, Int((t * 8).rounded(.up)))
        for i in 0..<min(shown, 8) {
            buttonCookie(c, 146 + CGFloat(i % 4) * 44, 284 + CGFloat(i / 4) * 30, 13)
        }
    }

    // MARK: Chapter 6 · The wedding

    private static let roseRed = Color(hex: 0xC46A7E)
    private static let rosePink = Color(hex: 0xE89F8C)
    private static let leaf = Color(hex: 0x5F7D5B)

    private static func quadPoint(_ a: CGPoint, _ ctrl: CGPoint, _ b: CGPoint, _ u: CGFloat) -> CGPoint {
        let w0 = (1 - u) * (1 - u)
        let w1 = 2 * (1 - u) * u
        let w2 = u * u
        return CGPoint(x: w0 * a.x + w1 * ctrl.x + w2 * b.x, y: w0 * a.y + w1 * ctrl.y + w2 * b.y)
    }

    /// A sagging wire of bulbs that glow in turn.
    private static func stringLights(_ c: GraphicsContext, _ t: Double, _ a: CGPoint, _ b: CGPoint,
                                     sag: CGFloat, count: Int, colors: [Color]) {
        let ctrl = CGPoint(x: (a.x + b.x) / 2, y: max(a.y, b.y) + sag)
        var wire = Path()
        wire.move(to: a)
        wire.addQuadCurve(to: b, control: ctrl)
        c.stroke(wire, with: .color(Theme.ink.opacity(0.45)), lineWidth: 1.5)
        for i in 0..<count {
            let p = quadPoint(a, ctrl, b, (CGFloat(i) + 0.5) / CGFloat(count))
            let color = colors[i % colors.count]
            var glow = c
            glow.opacity = 0.3 + 0.3 * abs(sin(t * .pi * 2 + Double(i)))
            Art.circle(glow, p.x, p.y + 6, 9, color)
            Art.circle(c, p.x, p.y + 6, 3.5, color)
        }
    }

    private static func bunting(_ c: GraphicsContext, _ a: CGPoint, _ b: CGPoint, sag: CGFloat, count: Int) {
        let ctrl = CGPoint(x: (a.x + b.x) / 2, y: max(a.y, b.y) + sag)
        var cord = Path()
        cord.move(to: a)
        cord.addQuadCurve(to: b, control: ctrl)
        c.stroke(cord, with: .color(Theme.ink.opacity(0.45)), lineWidth: 1.2)
        let colors: [UInt32] = [0xD98C8C, 0xE9C46A, 0x7E9F7A, 0x8C6BA8, 0xE89F8C]
        for i in 0..<count {
            let p = quadPoint(a, ctrl, b, (CGFloat(i) + 0.5) / CGFloat(count))
            var flag = Path()
            flag.move(to: CGPoint(x: p.x - 8, y: p.y))
            flag.addLine(to: CGPoint(x: p.x + 8, y: p.y))
            flag.addLine(to: CGPoint(x: p.x, y: p.y + 16))
            flag.closeSubpath()
            c.fill(flag, with: .color(Color(hex: colors[i % colors.count])))
        }
    }

    private static func gardenTree(_ c: GraphicsContext, _ x: CGFloat, _ base: CGFloat) {
        c.fill(Path(CGRect(x: x - 6, y: base - 90, width: 12, height: 90)), with: .color(Theme.wood))
        Art.circle(c, x - 22, base - 100, 30, leaf)
        Art.circle(c, x + 20, base - 104, 32, leaf)
        Art.circle(c, x, base - 130, 34, leaf)
        Art.circle(c, x - 6, base - 126, 18, Color(hex: 0x7E9F7A))
    }

    private static func petals(_ c: GraphicsContext, _ t: Double, count: Int, in rect: CGRect) {
        for i in 0..<count {
            let seed = Double(i) * 0.618_034
            let x = rect.minX + CGFloat(seed.truncatingRemainder(dividingBy: 1)) * rect.width
            let y = rect.minY + CGFloat((seed * 2.3 + t * 0.3).truncatingRemainder(dividingBy: 1)) * rect.height
            var p = c
            p.translateBy(x: x, y: y)
            p.rotate(by: .radians(seed * 6 + t * 2))
            Art.ellipse(p, 0, 0, 4.5, 2.6, i % 2 == 0 ? roseRed : rosePink)
        }
    }

    static func weddingGarden(_ c: GraphicsContext, _ t: Double) {
        c.fill(Path(CGRect(x: 0, y: 0, width: 340, height: 240)),
               with: .linearGradient(Gradient(colors: [Color(hex: 0x8C6BA8), Color(hex: 0xE89F8C)]),
                                     startPoint: .zero, endPoint: CGPoint(x: 0, y: 240)))
        c.fill(Path(CGRect(x: 0, y: 236, width: 340, height: 104)), with: .color(Color(hex: 0x7E9F7A)))
        Art.stroke(c, "M20 262l4-8M70 300l4-8M150 320l4-8M250 280l4-8M300 316l4-8", Color(hex: 0x6B8F71), 2.5)
        gardenTree(c, 34, 244)
        gardenTree(c, 306, 244)
        stringLights(c, t, CGPoint(x: 40, y: 104), CGPoint(x: 300, y: 104), sag: 46, count: 11,
                     colors: [Color(hex: 0xF9E08B), Color(hex: 0xFFF3E0), Color(hex: 0xF2A33A)])
        bunting(c, CGPoint(x: 44, y: 140), CGPoint(x: 296, y: 140), sag: 34, count: 12)
        // Long table with a white cloth and a small cake.
        c.fill(Path(CGRect(x: 66, y: 262, width: 6, height: 40)), with: .color(Theme.wood))
        c.fill(Path(CGRect(x: 268, y: 262, width: 6, height: 40)), with: .color(Theme.wood))
        Art.fill(c, "M56 236h228v30c-20 8-38-6-57 2s-38-6-57 2-38-6-57 2-38-6-57-2z", Color(hex: 0xFBF7F0))
        c.fill(Path(CGRect(x: 152, y: 214, width: 36, height: 22)), with: .color(Color(hex: 0xFFF3E0)))
        c.fill(Path(CGRect(x: 158, y: 198, width: 24, height: 16)), with: .color(Color(hex: 0xFFF3E0)))
        Art.circle(c, 170, 194, 5, roseRed)
        Art.stroke(c, "M152 224h36M158 206h24", rosePink, 2)
        for x in [96.0, 244] {
            Art.fill(c, "M\(Int(x) - 6) 236l2-14h8l2 14z", Color(hex: 0x9DB4A0))
            Art.circle(c, CGFloat(x) - 4, 218, 5, roseRed)
            Art.circle(c, CGFloat(x) + 4, 216, 5, Color(hex: 0xE9C46A))
        }
    }

    static func weddingArch(_ c: GraphicsContext, _ t: Double) {
        c.fill(Path(CGRect(x: 0, y: 0, width: 340, height: 340)),
               with: .linearGradient(Gradient(colors: [Color(hex: 0xFBE9E1), Color(hex: 0xF6E3D6)]),
                                     startPoint: .zero, endPoint: CGPoint(x: 0, y: 340)))
        c.fill(Path(CGRect(x: 0, y: 262, width: 340, height: 78)), with: .color(Color(hex: 0x9DB4A0)))
        // Rose arch.
        Art.stroke(c, "M62 290V150c0-96 216-96 216 0v140", leaf, 11)
        for i in 0..<15 {
            let u = CGFloat(i) / 14
            let angle = Double.pi * Double(1 - u)
            let x = 170 + CGFloat(cos(angle)) * 108
            let y = 150 - CGFloat(sin(angle)) * 76
            Art.circle(c, x, y, 7, i % 3 == 0 ? Color(hex: 0xE9C46A) : (i % 2 == 0 ? roseRed : rosePink))
        }
        for y in stride(from: 170.0, through: 270, by: 26) {
            Art.circle(c, 62, CGFloat(y), 6, rosePink)
            Art.circle(c, 278, CGFloat(y) + 12, 6, roseRed)
        }
        auntie(Art.place(c, 86, 132, 0.8), bride: true)
        groom(Art.place(c, 160, 128, 0.8))
        // Hedge in front of the couple, Ada with her basket, petals in the air.
        Art.fill(c, "M0 262c30-14 60-14 90-4s70 10 100 0 70-10 100 0 40 6 50 2v80H0z", Color(hex: 0x6B8F71))
        for x in stride(from: 20.0, through: 320, by: 38) {
            Art.circle(c, CGFloat(x), 266, 5, roseRed)
        }
        Art.ada(Art.place(c, -8, 214, 0.62))
        Art.fill(c, "M70 300h30l-4 18H74z", Theme.wood)
        Art.stroke(c, "M72 300c0-16 26-16 26 0", Theme.wood, 2.5)
        petals(c, t, count: 22, in: CGRect(x: 40, y: 60, width: 280, height: 240))
        c.fill(Path(CGRect(x: 0, y: 318, width: 340, height: 22)), with: .color(Color(hex: 0x9DB4A0)))
    }

    /// Draws a 170-pt figure turned by `angle` around its feet.
    private static func swaying(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ k: CGFloat, _ angle: Double) -> GraphicsContext {
        var g = c
        g.translateBy(x: x + 85 * k, y: y + 170 * k)
        g.rotate(by: .degrees(angle))
        g.scaleBy(x: k, y: k)
        g.translateBy(x: -85, y: -170)
        return g
    }

    static func weddingDance(_ c: GraphicsContext, _ t: Double) {
        c.fill(Path(CGRect(x: 0, y: 0, width: 340, height: 340)), with: .color(Color(hex: 0x3D405B)))
        for (x, y) in [(40.0, 30.0), (120, 18), (210, 40), (296, 22), (260, 70), (70, 74)] {
            Art.circle(c, CGFloat(x), CGFloat(y), 1.6, .white.opacity(0.8))
        }
        stringLights(c, t, CGPoint(x: -10, y: 70), CGPoint(x: 350, y: 70), sag: 50, count: 13,
                     colors: [Color(hex: 0xF9E08B), Color(hex: 0xE89F8C), Color(hex: 0xFFF3E0)])
        // Dance floor, seen past the edge of a guests' table.
        c.fill(Path(CGRect(x: 0, y: 244, width: 340, height: 96)), with: .color(Color(hex: 0xA97452)))
        Art.stroke(c, "M0 262h340M170 244L-60 340M170 244L60 340M170 244L170 340M170 244L280 340M170 244L400 340",
                   Color(hex: 0x8C5A3C), 2)
        // Nine and Grandpa sway towards each other.
        let sway = sin(t * .pi * 2) * 4
        Art.nine(swaying(c, 48, 120, 0.98, 6 + sway))
        Art.dede(swaying(c, 136, 116, 0.98, -6 + sway))
        c.fill(Path(CGRect(x: 0, y: 280, width: 340, height: 60)), with: .color(Color(hex: 0xFBF7F0)))
        Art.stroke(c, "M0 281h340", Color(hex: 0xE3DCCF), 3)
        Art.stroke(c, "M0 300h340", rosePink, 6)
        for x in [44.0, 92] {
            c.fill(Path(CGRect(x: CGFloat(x) - 4, y: 254, width: 8, height: 28)), with: .color(Color(hex: 0xFFF3E0)))
            var flame = c
            flame.opacity = 0.75 + 0.25 * abs(sin(t * .pi * 4 + x))
            Art.ellipse(flame, CGFloat(x), 248, 4, 7, Color(hex: 0xF9D27A))
        }
        teaGlass(c, 140, 250, 0.8)
        // Musical notes drifting up.
        for i in 0..<3 {
            let rise = CGFloat((Double(i) / 3 + t * 0.5).truncatingRemainder(dividingBy: 1))
            let x = 150 + CGFloat(i) * 22
            let y = 120 - rise * 70
            var note = c
            note.opacity = Double(1 - rise)
            Art.stroke(note, "M\(Int(x)) \(Int(y))v-16l10-3v16", Theme.thread, 2)
            Art.circle(note, x - 3, y, 3.5, Theme.thread)
            Art.circle(note, x + 7, y - 3, 3.5, Theme.thread)
        }
        Art.kitten(Art.place(c, 226, 222, 0.42), withYarn: false, accessory: SewingBox.find("kitten.bowtie"))
    }

}

/// Three-frame memory, shown as tilted polaroids. Tap to go on.
struct MemoryView: View {
    let chapter: Chapter
    let onDone: () -> Void

    @State private var frame = 0
    @State private var t: Double = 0

    init(chapter: Chapter, onDone: @escaping () -> Void) {
        self.chapter = chapter
        self.onDone = onDone
        #if DEBUG
        let start = UserDefaults.standard.integer(forKey: "memoryFrame")
        _frame = State(initialValue: min(Memories.framesPerChapter - 1, max(0, start)))
        #endif
    }

    private var tilt: Double { [-2.5, 1.8, -1.2][frame % 3] }

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("Skip") {
                        Track.memoryViewed(chapter: chapter.number, skipped: true)
                        onDone()
                    }
                        .font(Theme.ui(16, .bold))
                        .foregroundStyle(Theme.quiet)
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                Text(String(localized: "Memory · Chapter \(chapter.number)").kicker)
                    .font(Theme.ui(13, .heavy))
                    .tracking(1.4)
                    .foregroundStyle(Theme.quiet)
                    .padding(.top, 8)
                Text(chapter.title)
                    .font(Theme.title(30))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 4)
                Spacer(minLength: 12)
                MemoryArt(chapter: chapter.number, frame: frame, t: t)
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .padding(14)
                    .padding(.bottom, 34)
                    .background(Theme.thread, in: RoundedRectangle(cornerRadius: 8))
                    .shadow(color: Theme.ink.opacity(0.18), radius: 10, x: 0, y: 6)
                    .rotationEffect(.degrees(tilt))
                    .frame(maxWidth: 340)
                    .padding(.horizontal, 28)
                    .id(frame)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                            removal: .move(edge: .leading).combined(with: .opacity)))
                Spacer(minLength: 12)
                HStack(spacing: 8) {
                    ForEach(0..<Memories.framesPerChapter, id: \.self) { i in
                        Capsule()
                            .fill(i == frame ? Theme.yarn : Theme.dash)
                            .frame(width: i == frame ? 22 : 8, height: 8)
                    }
                }
                .padding(.bottom, 20)
                Group {
                    if frame == Memories.framesPerChapter - 1 {
                        Button("Stitch it into the quilt") {
                            Track.memoryViewed(chapter: chapter.number, skipped: false)
                            onDone()
                        }
                            .buttonStyle(PrimaryButtonStyle())
                    } else {
                        Image(systemName: "hand.tap")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundStyle(Theme.quiet)
                            .frame(height: 64)
                            .accessibilityLabel("Tap to continue")
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: advance)
        .onAppear(perform: play)
    }

    private func advance() {
        guard frame < Memories.framesPerChapter - 1 else { return }
        withAnimation(.easeInOut(duration: 0.4)) { frame += 1 }
        play()
    }

    private func play() {
        t = 0
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            withAnimation(.easeInOut(duration: 2.4)) { t = 1 }
        }
    }
}

struct MemoryArt: View, Animatable {
    let chapter: Int
    let frame: Int
    var t: Double

    var animatableData: Double {
        get { t }
        set { t = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let c = Art.fit(context, box: CGSize(width: 340, height: 340), in: size)
            Memories.draw(c, chapter: chapter, frame: frame, t: t)
        }
        .accessibilityElement()
        .accessibilityLabel(Memories.captions[chapter]?[min(frame, 2)].localized ?? String(localized: "A memory"))
    }
}

import SwiftUI

/// Wordless memories that open when a chapter quilt is finished: three
/// polaroid frames per chapter, drawn in a 340 x 340 box.
enum Memories {
    static let framesPerChapter = 3

    static func has(_ chapter: Chapter) -> Bool {
        (1...3).contains(chapter.number)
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
        default: homecoming(c, t)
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

    private static func window(_ c: GraphicsContext, _ rect: CGRect) {
        c.fill(Path(rect), with: .color(Color(hex: 0xBFDCEB)))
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

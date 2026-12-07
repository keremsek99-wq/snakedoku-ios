import SwiftUI

/// The wordless opening: a storm, Düğüm, the scattered quilt, and Purl waking
/// in the yarn basket. Four panels, tap to go on, skippable.
struct PrologueView: View {
    let onDone: () -> Void

    @State private var scene = 0
    @State private var t: Double = 0

    private let count = 4

    init(onDone: @escaping () -> Void) {
        self.onDone = onDone
        #if DEBUG
        let start = UserDefaults.standard.integer(forKey: "prologueScene")
        _scene = State(initialValue: min(count - 1, max(0, start)))
        #endif
    }

    private var dark: Bool { scene < 2 }

    var body: some View {
        ZStack {
            (dark ? Theme.night : Theme.paper)
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.6), value: scene)
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("Skip", action: onDone)
                        .font(Theme.ui(16, .bold))
                        .foregroundStyle(dark ? Theme.thread.opacity(0.8) : Theme.quiet)
                        .padding(.horizontal, 24)
                        .padding(.top, 12)
                }
                Spacer(minLength: 12)
                PrologueArt(scene: scene, t: t)
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 360)
                    .padding(.horizontal, 20)
                Spacer(minLength: 12)
                HStack(spacing: 8) {
                    ForEach(0..<count, id: \.self) { i in
                        Capsule()
                            .fill(i == scene ? Theme.yarn : (dark ? Theme.thread.opacity(0.3) : Theme.dash))
                            .frame(width: i == scene ? 22 : 8, height: 8)
                    }
                }
                .padding(.bottom, 20)
                Group {
                    if scene == count - 1 {
                        Button("Start stitching", action: onDone)
                            .buttonStyle(PrimaryButtonStyle())
                    } else {
                        Image(systemName: "hand.tap")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundStyle(dark ? Theme.thread.opacity(0.7) : Theme.quiet)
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
        guard scene < count - 1 else { return }
        withAnimation(.easeInOut(duration: 0.25)) { scene += 1 }
        play()
    }

    private func play() {
        t = 0
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            withAnimation(.easeOut(duration: 1.6)) { t = 1 }
        }
    }
}

struct PrologueArt: View, Animatable {
    let scene: Int
    var t: Double

    var animatableData: Double {
        get { t }
        set { t = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let c = Art.fit(context, box: CGSize(width: 340, height: 340), in: size)
            switch scene {
            case 0: PrologueScenes.storm(c, t: t)
            case 1: PrologueScenes.scatter(c, t: t)
            case 2: PrologueScenes.wake(c, t: t)
            default: PrologueScenes.promise(c, t: t)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(PrologueScenes.captions[min(scene, PrologueScenes.captions.count - 1)].localized)
    }
}

enum PrologueScenes {
    static let captions = [
        "A stormy night in Nine's sitting room. Her quilt rests on the armchair.",
        "The window bursts open, Düğüm the kitten leaps in and the quilt's patches scatter.",
        "In the yarn basket, a ball of yarn wakes up as Purl, with Nine's needle on its head.",
        "Nine smiles at the empty quilt frame. Purl is ready to stitch it back together.",
    ]

    private static let box = CGRect(x: 0, y: 0, width: 340, height: 340)

    // MARK: Scenes

    static func storm(_ c: GraphicsContext, t: Double) {
        room(c, wall: Color(hex: 0x2A3557))
        window(c, open: false, t: t)
        chair(c)
        quilt(c, scatter: 0)
        basket(c)
        Art.circle(c, 268, 252, 17, Theme.yarn)
    }

    static func scatter(_ c: GraphicsContext, t: Double) {
        room(c, wall: Color(hex: 0x2A3557))
        window(c, open: true, t: t)
        chair(c)
        quilt(c, scatter: t)
        basket(c)
        Art.circle(c, 268, 252, 17, Theme.yarn)
        // Düğüm leaps in through the window.
        var k = c
        let x = 150 - 70 * t
        let y = 50 + 110 * t
        k.translateBy(x: x, y: y)
        k.scaleBy(x: 0.55, y: 0.55)
        Art.kitten(k, withYarn: false)
    }

    static func wake(_ c: GraphicsContext, t: Double) {
        room(c, wall: Theme.linenDeep)
        // Morning light.
        c.fill(Path(ellipseIn: CGRect(x: 230, y: 30, width: 70, height: 70)), with: .color(Theme.button.opacity(0.35)))
        basketLarge(c)
        // The yarn ball unwinds upward into Purl.
        let body = Art.p("M170 226c-40-40 40-70 0-118")
        let grow = CGFloat(min(1, t * 1.4))
        let shown = body.trimmedPath(from: 0, to: grow)
        c.stroke(shown, with: .color(Theme.yarnDark), style: StrokeStyle(lineWidth: 22, lineCap: .round))
        c.stroke(shown, with: .color(Theme.yarn), style: StrokeStyle(lineWidth: 18, lineCap: .round))
        c.stroke(shown, with: .color(Theme.yarnLight),
                 style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [4, 7]))
        Art.circle(c, 170, 232, 32, Theme.yarn)
        Art.stroke(c, "M144 222c14 8 34 6 50-8M140 240c20 4 38-4 54-20M150 256c16-8 28-20 34-38", Theme.yarnLight, 3)
        if t > 0.55 {
            let appear = CGFloat(min(1, (t - 0.55) / 0.3))
            Art.purlHead(c, center: CGPoint(x: 170, y: 104), radius: 24 * appear,
                         direction: CGVector(dx: 0, dy: -1), mood: .normal)
        }
        if t > 0.85 {
            for (x, y) in [(120.0, 86.0), (222.0, 70.0), (214.0, 132.0)] {
                sparkle(c, CGPoint(x: x, y: y), 7)
            }
        }
    }

    static func promise(_ c: GraphicsContext, t: Double) {
        room(c, wall: Theme.linenDeep)
        // The empty quilt frame waiting for patches.
        let frame = CGRect(x: 190, y: 56, width: 132, height: 188)
        c.fill(Path(roundedRect: frame, cornerRadius: 8), with: .color(Theme.linen))
        c.stroke(Path(roundedRect: frame, cornerRadius: 8), with: .color(Theme.wood), lineWidth: 6)
        for row in 0..<4 {
            for col in 0..<3 {
                let slot = CGRect(x: 200 + CGFloat(col) * 39, y: 68 + CGFloat(row) * 43, width: 34, height: 38)
                let first = row == 0 && col == 0
                c.fill(Path(roundedRect: slot, cornerRadius: 4), with: .color(first ? Theme.blush : Theme.linen))
                c.stroke(Path(roundedRect: slot, cornerRadius: 4), with: .color(first ? Theme.yarn : Theme.dash),
                         style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            }
        }
        // Nine slides in, smiling.
        var nine = c
        nine.translateBy(x: CGFloat(-40 * (1 - t)), y: 140)
        nine.scaleBy(x: 1.15, y: 1.15)
        nine.opacity = t
        Art.nine(nine)
        // Purl climbs the frame.
        var purl = c
        purl.translateBy(x: 168, y: 214)
        purl.scaleBy(x: 1.3, y: 1.3)
        Art.purlPeek(purl)
    }

    // MARK: Props

    private static func room(_ c: GraphicsContext, wall: Color) {
        let shape = Path(roundedRect: box, cornerRadius: 36)
        c.fill(shape, with: .color(wall))
        var floor = c
        floor.clip(to: shape)
        floor.fill(Path(CGRect(x: 0, y: 276, width: 340, height: 64)), with: .color(Color(hex: 0x6B4A35)))
        floor.fill(Path(CGRect(x: 0, y: 276, width: 340, height: 5)), with: .color(Color(hex: 0x4E3527)))
    }

    private static func window(_ c: GraphicsContext, open: Bool, t: Double) {
        let sky = CGRect(x: 110, y: 36, width: 120, height: 128)
        c.fill(Path(sky), with: .color(Color(hex: 0x161D33)))
        var rain = c
        rain.clip(to: Path(sky))
        var drops = Path()
        let shift = CGFloat(t * 60)
        for i in 0..<14 {
            for j in 0..<5 {
                let x = sky.minX + CGFloat(i) * 10 + CGFloat(j % 2) * 5
                let y = sky.minY - 30 + CGFloat(j) * 34 + shift + CGFloat(i % 3) * 9
                drops.move(to: CGPoint(x: x, y: y))
                drops.addLine(to: CGPoint(x: x - 6, y: y + 14))
            }
        }
        rain.stroke(drops, with: .color(Theme.thread.opacity(0.35)), lineWidth: 1.5)
        if t > 0.5 && t < 0.8 {
            rain.fill(Path(sky), with: .color(.white.opacity(0.18)))
            Art.stroke(c, "M182 46l-20 44h18l-16 40", Theme.button, 4)
        }
        if open {
            Art.fill(c, "M110 36L74 24V176L110 164Z", Color(hex: 0x34406A))
            Art.stroke(c, "M110 36L74 24V176L110 164Z", Theme.wood, 5)
            Art.fill(c, "M230 36L266 24V176L230 164Z", Color(hex: 0x34406A))
            Art.stroke(c, "M230 36L266 24V176L230 164Z", Theme.wood, 5)
            // Wind swirling into the room.
            Art.stroke(c, "M150 90c30 20 60 10 90 40s40 30 70 20", Theme.thread.opacity(0.4), 2)
            Art.stroke(c, "M130 130c20 30 60 20 80 50", Theme.thread.opacity(0.3), 2)
        } else {
            c.stroke(Path(roundedRect: sky, cornerRadius: 4), with: .color(Theme.wood), lineWidth: 8)
            Art.stroke(c, "M170 36V164M110 100H230", Theme.wood, 5)
        }
    }

    private static func chair(_ c: GraphicsContext) {
        c.fill(Path(roundedRect: CGRect(x: 70, y: 168, width: 150, height: 100), cornerRadius: 26), with: .color(Theme.sage))
        c.fill(Path(roundedRect: CGRect(x: 52, y: 212, width: 34, height: 66), cornerRadius: 14), with: .color(Theme.sageDark))
        c.fill(Path(roundedRect: CGRect(x: 204, y: 212, width: 34, height: 66), cornerRadius: 14), with: .color(Theme.sageDark))
        c.fill(Path(roundedRect: CGRect(x: 76, y: 244, width: 138, height: 34), cornerRadius: 10), with: .color(Theme.sageDark))
    }

    /// Twelve patches on the chair; `scatter` throws them around the room.
    private static func quilt(_ c: GraphicsContext, scatter s: Double) {
        let palette = Chapter(number: 1).palette
        for i in 0..<12 {
            let col = i % 4
            let row = i / 4
            let size: CGFloat = 25
            let home = CGPoint(x: 96 + CGFloat(col) * 27 + size / 2, y: 180 + CGFloat(row) * 27 + size / 2)
            let dx = CGFloat(cos(Double(i) * 2.3)) * 120 * CGFloat(s)
            let dy = -(CGFloat(abs(sin(Double(i) * 1.7))) * 110 + 20) * CGFloat(s)
            var k = c
            k.translateBy(x: home.x + dx, y: home.y + dy)
            k.rotate(by: .radians(Double(i % 2 == 0 ? 1 : -1) * (0.6 + 0.1 * Double(i)) * s))
            let rect = CGRect(x: -size / 2, y: -size / 2, width: size, height: size)
            PatchPainter.fabric(k, rect: rect, color: palette[i % palette.count],
                                motif: PatchDesign.Motif.allCases[i % PatchDesign.Motif.allCases.count])
            k.stroke(Path(rect), with: .color(Theme.thread.opacity(0.7)), style: StrokeStyle(lineWidth: 1.2, dash: [3, 2]))
        }
    }

    private static func basket(_ c: GraphicsContext) {
        let rect = CGRect(x: 242, y: 252, width: 64, height: 34)
        c.fill(Path(roundedRect: rect, cornerRadius: 8), with: .color(Theme.wood))
        Art.stroke(c, "M246 262H302M246 272H302M246 281H302", Color(hex: 0x6B4A35), 2)
    }

    private static func basketLarge(_ c: GraphicsContext) {
        let rect = CGRect(x: 96, y: 228, width: 148, height: 70)
        c.fill(Path(roundedRect: rect, cornerRadius: 16), with: .color(Theme.wood))
        Art.stroke(c, "M104 246H236M104 262H236M104 278H236", Color(hex: 0x6B4A35), 3)
        Art.stroke(c, "M130 232V296M170 232V296M210 232V296", Color(hex: 0x6B4A35).opacity(0.6), 2)
        c.fill(Path(ellipseIn: CGRect(x: 90, y: 218, width: 160, height: 22)), with: .color(Color(hex: 0xA97452)))
    }

    private static func sparkle(_ c: GraphicsContext, _ p: CGPoint, _ r: CGFloat) {
        var star = Path()
        star.move(to: CGPoint(x: p.x, y: p.y - r))
        star.addQuadCurve(to: CGPoint(x: p.x + r, y: p.y), control: p)
        star.addQuadCurve(to: CGPoint(x: p.x, y: p.y + r), control: p)
        star.addQuadCurve(to: CGPoint(x: p.x - r, y: p.y), control: p)
        star.addQuadCurve(to: CGPoint(x: p.x, y: p.y - r), control: p)
        c.fill(star, with: .color(Theme.button))
    }
}

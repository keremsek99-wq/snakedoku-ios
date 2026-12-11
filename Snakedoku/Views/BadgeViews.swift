import SwiftUI

/// How a pin is shown: found, still to earn, or (secret) wrapped in paper.
enum PinState: Hashable {
    case earned, locked, wrapped
}

/// Nine's pins, drawn from code in a 100 x 100 box.
enum PinArt {
    static let shaft = Color(hex: 0xB0B7BE)
    static let shaftLight = Color(hex: 0xE3E7EB)
    static let lockedHead = Color(hex: 0xDDD3C3)
    static let paper = Color(hex: 0xEADBC3)
    static let paperDark = Color(hex: 0xC9B48F)
    static let twine = Color(hex: 0xB98B5E)

    /// A darker shade of a head colour for its rim.
    static func rim(_ hex: UInt32) -> Color {
        let r = Double((hex >> 16) & 0xFF) * 0.72, g = Double((hex >> 8) & 0xFF) * 0.72, b = Double(hex & 0xFF) * 0.72
        return Color(red: r / 255, green: g / 255, blue: b / 255)
    }

    static func draw(_ c: GraphicsContext, badge: Badge, state: PinState) {
        let head = CGPoint(x: 46, y: 42)
        // The shaft runs from under the head down to the right, as if stuck in a cushion.
        var line = Path()
        line.move(to: head)
        line.addLine(to: CGPoint(x: 82, y: 90))
        c.stroke(line, with: .color(shaft), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
        c.stroke(line, with: .color(shaftLight.opacity(0.8)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))

        switch state {
        case .wrapped:
            wrapped(c, center: head)
        case .earned, .locked:
            let fill = state == .earned ? badge.color : lockedHead
            let edge = state == .earned ? rim(badge.hex) : Color(hex: 0xBFB29E)
            let shape = headPath(badge.head, center: head)
            // Rim first, then the fill over it: only the outer edge shows, so the
            // flower's overlapping petals read as one shape.
            c.stroke(shape, with: .color(edge), style: StrokeStyle(lineWidth: 6, lineJoin: .round))
            c.fill(shape, with: .color(fill))
            Art.ellipse(c, head.x - 11, head.y - 13, 8, 5, .white.opacity(state == .earned ? 0.35 : 0.25))
            let ink: Color = state == .earned ? (badge.isLight ? Theme.ink : .white) : Theme.quiet.opacity(0.45)
            glyph(c, badge.glyph, center: head, ink: ink)
        }
    }

    static func headPath(_ head: PinHead, center p: CGPoint) -> Path {
        switch head {
        case .round:
            return Path(ellipseIn: CGRect(x: p.x - 30, y: p.y - 30, width: 60, height: 60))
        case .flower:
            var path = Path()
            for k in 0..<6 {
                let a = Double(k) * .pi / 3 - .pi / 2
                let x = p.x + CGFloat(cos(a)) * 19, y = p.y + CGFloat(sin(a)) * 19
                path.addEllipse(in: CGRect(x: x - 14, y: y - 14, width: 28, height: 28))
            }
            path.addEllipse(in: CGRect(x: p.x - 22, y: p.y - 22, width: 44, height: 44))
            return path
        case .star:
            var path = Path()
            for k in 0..<10 {
                let a = Double(k) * .pi / 5 - .pi / 2
                let r: CGFloat = k % 2 == 0 ? 36 : 22
                let pt = CGPoint(x: p.x + CGFloat(cos(a)) * r, y: p.y + CGFloat(sin(a)) * r + 3)
                if k == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            path.closeSubpath()
            return path
        case .heart:
            var path = Path()
            path.move(to: CGPoint(x: p.x, y: p.y + 30))
            path.addCurve(to: CGPoint(x: p.x - 32, y: p.y - 8),
                          control1: CGPoint(x: p.x - 18, y: p.y + 18), control2: CGPoint(x: p.x - 32, y: p.y + 8))
            path.addCurve(to: CGPoint(x: p.x, y: p.y - 18),
                          control1: CGPoint(x: p.x - 32, y: p.y - 30), control2: CGPoint(x: p.x - 6, y: p.y - 30))
            path.addCurve(to: CGPoint(x: p.x + 32, y: p.y - 8),
                          control1: CGPoint(x: p.x + 6, y: p.y - 30), control2: CGPoint(x: p.x + 32, y: p.y - 30))
            path.addCurve(to: CGPoint(x: p.x, y: p.y + 30),
                          control1: CGPoint(x: p.x + 32, y: p.y + 8), control2: CGPoint(x: p.x + 18, y: p.y + 18))
            path.closeSubpath()
            return path
        }
    }

    /// The glyph's 40 x 40 box, fitted to the middle of the head.
    static func glyph(_ c: GraphicsContext, _ g: PinGlyph, center p: CGPoint, ink: Color) {
        if let text = g.text {
            let sizes: [CGFloat] = [0, 30, 26, 21, 17]
            let size = sizes[min(4, max(1, text.count))]
            c.draw(Text(text).font(.system(size: size, weight: .heavy, design: .rounded)).foregroundColor(ink),
                   at: CGPoint(x: p.x, y: p.y + 1))
            return
        }
        var k = c
        k.translateBy(x: p.x - 16, y: p.y - 16)
        k.scaleBy(x: 0.8, y: 0.8)
        if let fill = g.fill { Art.fill(k, fill, ink) }
        if let stroke = g.stroke { Art.stroke(k, stroke, ink, g.lineWidth) }
        for dot in g.dots {
            let rect = CGRect(x: dot.x - dot.rx, y: dot.y - dot.ry, width: dot.rx * 2, height: dot.ry * 2)
            if dot.filled {
                k.fill(Path(ellipseIn: rect), with: .color(ink))
            } else {
                k.stroke(Path(ellipseIn: rect), with: .color(ink), lineWidth: g.lineWidth)
            }
        }
    }

    /// A secret pin: its head wrapped in a twist of paper tied with twine.
    static func wrapped(_ c: GraphicsContext, center p: CGPoint) {
        var paperPath = Path()
        paperPath.move(to: CGPoint(x: p.x - 26, y: p.y - 22))
        paperPath.addLine(to: CGPoint(x: p.x + 22, y: p.y - 28))
        paperPath.addLine(to: CGPoint(x: p.x + 28, y: p.y + 20))
        paperPath.addLine(to: CGPoint(x: p.x - 20, y: p.y + 27))
        paperPath.closeSubpath()
        c.fill(paperPath, with: .color(paper))
        c.stroke(paperPath, with: .color(paperDark), style: StrokeStyle(lineWidth: 2.2, lineJoin: .round))
        // Folds.
        var folds = Path()
        folds.move(to: CGPoint(x: p.x - 26, y: p.y - 22))
        folds.addLine(to: CGPoint(x: p.x - 6, y: p.y - 4))
        folds.move(to: CGPoint(x: p.x + 28, y: p.y + 20))
        folds.addLine(to: CGPoint(x: p.x + 10, y: p.y + 6))
        c.stroke(folds, with: .color(paperDark.opacity(0.6)), lineWidth: 1.4)
        // Twine.
        var twinePath = Path()
        twinePath.move(to: CGPoint(x: p.x - 24, y: p.y + 2))
        twinePath.addLine(to: CGPoint(x: p.x + 25, y: p.y - 4))
        c.stroke(twinePath, with: .color(twine), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
        c.draw(Text("?").font(.system(size: 24, weight: .heavy, design: .serif)).foregroundColor(Theme.quiet),
               at: CGPoint(x: p.x + 1, y: p.y + 13))
    }
}

/// One pin at any size.
struct BadgePin: View {
    let badge: Badge
    let state: PinState

    var body: some View {
        Canvas { context, size in
            PinArt.draw(Art.fit(context, box: CGSize(width: 100, height: 100), in: size), badge: badge, state: state)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Nine's tomato pincushion with every found pin stuck in it (the pincushion tab's picture).
struct PincushionView: View {
    let earned: Set<String>

    var body: some View {
        Canvas { context, size in
            let c = Art.fit(context, box: CGSize(width: 300, height: 160), in: size)
            // Shadow and cushion.
            Art.ellipse(c, 150, 142, 112, 10, Theme.ink.opacity(0.08))
            let cushion = Path(ellipseIn: CGRect(x: 40, y: 52, width: 220, height: 92))
            c.fill(cushion, with: .color(Theme.yarn))
            for x in [88.0, 150.0, 212.0] {
                var seam = Path()
                seam.move(to: CGPoint(x: 150, y: 54))
                seam.addQuadCurve(to: CGPoint(x: x, y: 142), control: CGPoint(x: x + (x - 150) * 0.55, y: 92))
                c.stroke(seam, with: .color(Theme.yarnDark.opacity(0.55)), lineWidth: 2)
            }
            c.stroke(cushion, with: .color(Theme.yarnDark), lineWidth: 3)
            Art.ellipse(c, 112, 72, 26, 8, .white.opacity(0.18))
            // Leaves and the little strawberry on its string.
            Art.fill(c, "M150 58l-12-12 9 2-2-10 7 8 6-9v10l10-2-9 11z", Theme.sage)
            Art.stroke(c, "M232 120c14 6 18 16 16 26", Theme.yarnDark, 2)
            Art.fill(c, "M240 142c8-2 16 2 14 10s-8 10-12 4-6-12-2-14z", Theme.yarnLight)
            // Found pins, in a fixed order across the top of the cushion.
            for (i, badge) in Badges.all.enumerated() where earned.contains(badge.id) {
                let row = i % 2
                let col = i / 2
                let x = 64 + CGFloat(col) * 13.5 + CGFloat(row) * 6
                let y = 68 + CGFloat(row) * 22 + abs(x - 150) * 0.12
                var shaftPath = Path()
                shaftPath.move(to: CGPoint(x: x, y: y))
                shaftPath.addLine(to: CGPoint(x: x + 4, y: y + 12))
                c.stroke(shaftPath, with: .color(PinArt.shaft), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                let head = Path(ellipseIn: CGRect(x: x - 6, y: y - 6, width: 12, height: 12))
                c.fill(head, with: .color(badge.color))
                c.stroke(head, with: .color(PinArt.rim(badge.hex)), lineWidth: 1.4)
                Art.circle(c, x - 2, y - 2.5, 1.6, .white.opacity(0.5))
            }
        }
        .aspectRatio(300 / 160, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// One pin in the pincushion tab's grid.
struct BadgeCell: View {
    let badge: Badge
    let earned: Bool
    let stats: BadgeStats

    private var state: PinState {
        if earned { return .earned }
        return badge.isSecret ? .wrapped : .locked
    }

    private var title: String {
        badge.isSecret && !earned ? String(localized: "Secret pin") : badge.displayTitle
    }

    private var status: String {
        if earned || !badge.isSecret {
            guard !earned, let (have, need) = badge.rule.progress(stats), need > 1 else { return badge.displayDetail }
            return "\(badge.displayDetail) · \(have)/\(need)"
        }
        return badge.displayHint
    }

    var body: some View {
        VStack(spacing: 6) {
            BadgePin(badge: badge, state: state)
                .frame(width: 58, height: 58)
            Text(title)
                .font(Theme.ui(13, .bold))
                .foregroundStyle(earned ? Theme.ink : Theme.quiet)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .frame(height: 34)
            Text(status)
                .font(badge.isSecret && !earned ? Theme.ui(11, .semibold).italic() : Theme.ui(11, .heavy))
                .foregroundStyle(earned ? Theme.sewn : Theme.quiet)
                .lineLimit(4)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.75)
                .frame(maxHeight: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 6)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(earned ? badge.color.opacity(0.7) : Theme.grid, lineWidth: earned ? 2.5 : 2)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title). \(status)")
    }
}

// MARK: - The note when a pin is found

struct BadgeToast: View {
    let badge: Badge

    var body: some View {
        HStack(spacing: 12) {
            BadgePin(badge: badge, state: .earned)
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(badge.isSecret ? String(localized: "Secret pin found").kicker : String(localized: "New pin").kicker)
                    .font(Theme.ui(11, .heavy))
                    .foregroundStyle(badge.isSecret ? Theme.yarnDark : Theme.quiet)
                Text(badge.displayTitle)
                    .font(Theme.ui(16, .heavy))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .padding(.leading, 12)
        .padding(.trailing, 18)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(badge.color.opacity(0.6), lineWidth: 2))
        .shadow(color: Theme.ink.opacity(0.16), radius: 12, y: 4)
        .padding(.horizontal, 20)
        .accessibilityElement(children: .combine)
    }
}

/// Shows newly found pins one at a time at the top of whatever screen is open.
struct BadgeToastHost: ViewModifier {
    @ObservedObject var progress: ProgressStore
    @State private var showing: Badge? = nil

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let badge = showing {
                    BadgeToast(badge: badge)
                        .padding(.top, 4)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .onTapGesture { hide(badge) }
                        .zIndex(10)
                }
            }
            .onReceive(progress.$newBadges) { queue in
                // CI screenshots show a note only when one is asked for (-demoBadge),
                // not for pins the sample progress happens to earn.
                if Ads.screenshotMode && UserDefaults.standard.string(forKey: "demoBadge") == nil {
                    if !queue.isEmpty { progress.newBadges.removeAll() }
                    return
                }
                guard showing == nil, let next = queue.first else { return }
                show(next)
            }
    }

    private func show(_ badge: Badge) {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) { showing = badge }
        if progress.newBadges.first == badge { progress.newBadges.removeFirst() }
        Haptics.number()
        let seconds = Ads.screenshotMode ? 30.0 : 2.8
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { hide(badge) }
    }

    private func hide(_ badge: Badge) {
        guard showing == badge else { return }
        withAnimation(.easeIn(duration: 0.25)) { showing = nil }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            guard showing == nil, let next = progress.newBadges.first else { return }
            show(next)
        }
    }
}

extension View {
    func badgeToasts(_ progress: ProgressStore) -> some View {
        modifier(BadgeToastHost(progress: progress))
    }
}

// MARK: - Game Center artwork

/// A pin on a round felt patch: the achievement picture uploaded to App Store Connect.
struct BadgeMedal: View {
    let badge: Badge

    var body: some View {
        Canvas { context, size in
            let c = Art.fit(context, box: CGSize(width: 100, height: 100), in: size)
            c.fill(Path(CGRect(x: 0, y: 0, width: 100, height: 100)), with: .color(Theme.paper))
            Art.circle(c, 50, 50, 46, Theme.card)
            c.stroke(Path(ellipseIn: CGRect(x: 8, y: 8, width: 84, height: 84)), with: .color(Theme.dash),
                     style: StrokeStyle(lineWidth: 1.6, dash: [3.2, 2.6]))
            var pin = c
            pin.translateBy(x: 14, y: 13)
            pin.scaleBy(x: 0.74, y: 0.74)
            PinArt.draw(pin, badge: badge, state: .earned)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

#if DEBUG
/// CI only (-exportBadgeArt YES): writes every pin's 1024 x 1024 achievement picture
/// to Documents/badge-art, where the workflow copies them from.
enum BadgeArtExport {
    @MainActor
    static func runIfAsked() {
        guard UserDefaults.standard.bool(forKey: "exportBadgeArt"),
              let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let dir = docs.appendingPathComponent("badge-art", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for badge in Badges.all {
            let renderer = ImageRenderer(content: BadgeMedal(badge: badge).frame(width: 1024, height: 1024))
            renderer.scale = 1
            renderer.isOpaque = true
            if let data = renderer.uiImage?.jpegData(compressionQuality: 0.95) {
                try? data.write(to: dir.appendingPathComponent("\(badge.id).jpg"))
            }
        }
    }
}
#endif

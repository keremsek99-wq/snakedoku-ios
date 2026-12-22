import SwiftUI

/// Rewards should feel like rewards (1.3.1). Needles that arrive get a moment of
/// their own. 1.5.1: the moment says where they came from and lands them in the box.
struct NeedleReward: Identifiable, Equatable {
    /// One reason for the needles: "Hard patch +1", "Gold thread 5 +2".
    struct Part: Identifiable, Equatable {
        let label: String
        let amount: Int
        var id: String { label }
    }

    let id = UUID()
    let amount: Int
    /// Needles in the box after this reward; the card counts up to it.
    var total: Int? = nil
    /// Where the needles came from. Empty for a needle box or a pack.
    var parts: [Part] = []
}

enum RewardChime {
    /// A rising four-note figure, the same voice as the patch tunes.
    static func play() {
        Sound.shared.sequence([(midi: 76, delay: 0), (midi: 79, delay: 0.08),
                               (midi: 84, delay: 0.16), (midi: 88, delay: 0.27)])
    }

    /// One plucked note per button sewn on at the end of a patch, rising.
    static func sewn(_ index: Int) {
        let steps = [0, 4, 7, 12]
        Sound.shared.button(note: 74 + steps[min(index, steps.count - 1)])
    }
}

/// A four-point sparkle, the twinkle on gold things.
struct Sparkle: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let w = rect.width / 2
        let h = rect.height / 2
        let k: CGFloat = 0.2
        var p = Path()
        p.move(to: CGPoint(x: c.x, y: c.y - h))
        p.addQuadCurve(to: CGPoint(x: c.x + w, y: c.y), control: CGPoint(x: c.x + w * k, y: c.y - h * k))
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y + h), control: CGPoint(x: c.x + w * k, y: c.y + h * k))
        p.addQuadCurve(to: CGPoint(x: c.x - w, y: c.y), control: CGPoint(x: c.x - w * k, y: c.y + h * k))
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - h), control: CGPoint(x: c.x - w * k, y: c.y - h * k))
        p.closeSubpath()
        return p
    }
}

extension View {
    /// A sewn-on label: a thin edge and a running stitch just inside it.
    func stitchedEdge(cornerRadius: CGFloat, color: Color = Theme.button, inset: CGFloat = 6) -> some View {
        overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(color.opacity(0.7), lineWidth: 1.5)
        )
        .overlay(
            RoundedRectangle(cornerRadius: max(2, cornerRadius - inset), style: .continuous)
                .stroke(color, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [5, 4]))
                .padding(inset)
        )
    }
}

/// Needles arriving (1.5.1 look): a sewn-on label with the count and where it came from.
/// The needles drop into a small needle button whose badge counts up, the same badge as
/// the one under the board, so the player sees their box grow even where that button is hidden.
/// Taps pass through; it clears itself.
struct NeedleRewardBurst: View {
    let reward: NeedleReward
    var onDone: () -> Void

    @State private var shown: CGFloat = 0
    @State private var landed = false
    @State private var counted = false
    @State private var bump = false

    private var needles: Int { min(max(reward.amount, 1), 8) }

    private struct Spot {
        let degrees: Double
        let radius: CGFloat
        let size: CGFloat
    }

    /// Irregular on purpose: evenly spaced rays read as a clock face.
    private static let spots: [Spot] = [
        Spot(degrees: -100, radius: 64, size: 18), Spot(degrees: -38, radius: 70, size: 11),
        Spot(degrees: 12, radius: 62, size: 15), Spot(degrees: 58, radius: 72, size: 9),
        Spot(degrees: 118, radius: 66, size: 14), Spot(degrees: 160, radius: 74, size: 10),
        Spot(degrees: 205, radius: 60, size: 13), Spot(degrees: 238, radius: 72, size: 8),
    ]

    /// How far the needles fall to reach the little needle button at the card's foot.
    private var drop: CGFloat {
        let source: CGFloat = reward.parts.isEmpty ? 24 : CGFloat(reward.parts.count) * 24
        return 75 + 58 + source + 14 + 23
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.32 * shown).ignoresSafeArea()
            card
                .rotationEffect(.degrees(-8 * Double(1 - shown)))
                .scaleEffect(0.55 + 0.45 * shown)
                .opacity(Double(shown))
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("+\(reward.amount) needles"))
        .onAppear(perform: run)
    }

    private var card: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(Theme.goldWash)
                    .frame(width: 118, height: 118)
                ForEach(Array(Self.spots.enumerated()), id: \.offset) { index, spot in
                    Sparkle()
                        .fill(index.isMultiple(of: 2) ? Theme.button : Theme.yarnLight)
                        .frame(width: spot.size, height: spot.size)
                        .offset(x: CGFloat(cos(spot.degrees * .pi / 180)) * spot.radius * shown,
                                y: CGFloat(sin(spot.degrees * .pi / 180)) * spot.radius * shown)
                        .opacity(landed ? 0 : Double(shown))
                        .animation(.easeOut(duration: 0.3), value: landed)
                }
                ForEach(0..<needles, id: \.self) { i in
                    NeedleIcon(size: 50)
                        .rotationEffect(.degrees(Double(i) * 24 - Double(needles - 1) * 12))
                        .offset(x: CGFloat(i) * 10 - CGFloat(needles - 1) * 5)
                        .offset(y: landed ? drop : 0)
                        .scaleEffect(landed ? 0.35 : 1)
                        .opacity(landed ? 0 : 1)
                        .animation(.easeIn(duration: 0.32).delay(Double(i) * 0.05), value: landed)
                }
            }
            .frame(height: 150)
            .zIndex(1)

            Text(verbatim: "+\(reward.amount)")
                .font(Theme.title(50))
                .foregroundStyle(Theme.ink)
                .frame(height: 58)

            source
                .padding(.horizontal, 6)

            if let total = reward.total {
                needleButton(count: counted ? total : max(0, total - reward.amount))
                    .padding(.top, 14)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 22)
        .frame(width: 264)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .stitchedEdge(cornerRadius: 26)
        .shadow(color: .black.opacity(0.2), radius: 18, y: 8)
    }

    @ViewBuilder
    private var source: some View {
        if reward.parts.isEmpty {
            Text("Into the needle box")
                .font(Theme.ui(15, .heavy))
                .foregroundStyle(Theme.yarnDark)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(height: 24)
        } else {
            VStack(spacing: 0) {
                ForEach(reward.parts) { part in
                    HStack(spacing: 8) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(Theme.button)
                        Text(verbatim: part.label)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Spacer(minLength: 6)
                        Text(verbatim: "+\(part.amount)")
                            .monospacedDigit()
                    }
                    .font(Theme.ui(14, .heavy))
                    .foregroundStyle(Theme.goldText)
                    .frame(height: 24)
                }
            }
        }
    }

    /// The needle button from under the board, small, with its count badge.
    private func needleButton(count: Int) -> some View {
        NeedleIcon(size: 24)
            .frame(width: 46, height: 46)
            .background(Theme.paper, in: Circle())
            .overlay(Circle().stroke(Theme.grid, lineWidth: 2))
            .overlay(alignment: .topTrailing) {
                Text(verbatim: "\(count)")
                    .font(Theme.ui(13, .heavy).monospacedDigit())
                    .foregroundStyle(.white)
                    .contentTransition(.numericText(value: Double(count)))
                    .padding(.horizontal, 6)
                    .frame(minWidth: 22, minHeight: 22)
                    .background(Theme.sewn, in: Capsule())
                    .offset(x: 8, y: -6)
            }
            .scaleEffect(bump ? 1.2 : 1)
    }

    private func run() {
        // CI screenshots: hold the card at its peak, needles in the air, the new count shown.
        guard !Ads.screenshotMode else {
            shown = 1
            counted = true
            return
        }
        Haptics.step()
        withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) { shown = 1 }
        later(0.75) { landed = true }
        for i in 0..<needles {
            later(0.75 + Double(i) * 0.05 + 0.3) { Haptics.step() }
        }
        later(1.15) {
            Haptics.solved()
            RewardChime.play()
            withAnimation(.spring(response: 0.32, dampingFraction: 0.5)) {
                counted = true
                bump = true
            }
        }
        later(1.45) { withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { bump = false } }
        later(2.1) { withAnimation(.easeOut(duration: 0.22)) { shown = 0 } }
        later(2.35) { onDone() }
    }

    private func later(_ seconds: Double, _ work: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }
}

/// The needles a card hands out (a chapter's 3, a finished set's 5): a sewn-on label that
/// pops in a moment after the card, with the chime and a tap, instead of sitting there.
struct NeedleRewardBadge: View {
    let text: LocalizedStringKey
    var compact = false

    @State private var shown = false

    var body: some View {
        HStack(spacing: 6) {
            NeedleIcon(size: compact ? 16 : 22)
            Text(text)
                .font(Theme.ui(compact ? 12 : 15, .heavy))
                .foregroundStyle(Theme.goldText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            if !compact {
                Sparkle()
                    .fill(Theme.button)
                    .frame(width: 12, height: 12)
            }
        }
        .padding(.horizontal, compact ? 10 : 14)
        .padding(.vertical, compact ? 4 : 7)
        .background(Theme.goldWash, in: Capsule())
        .overlay(Capsule().stroke(Theme.button, lineWidth: compact ? 1.5 : 2))
        .overlay(
            Capsule()
                .stroke(Theme.button.opacity(0.8), style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [3, 3]))
                .padding(compact ? 2.5 : 3.5)
        )
        .scaleEffect(shown ? 1 : 0.4)
        .rotationEffect(.degrees(shown ? 0 : -12))
        .opacity(shown ? 1 : 0)
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.55).delay(0.45)) { shown = true }
            guard !Ads.screenshotMode else {
                shown = true
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                Haptics.solved()
                RewardChime.play()
            }
        }
    }
}

// MARK: - Patch buttons (1.5.1)

/// Under "Patch stitched": one sewing button per thing the patch could earn, sewn on one
/// by one with a rising note. An empty dashed outline is a button not earned this time,
/// with the reason in two words, so the rule teaches itself.
struct PatchRewardsRow: View {
    let tokens: [PatchToken]

    @State private var sewn = 0

    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .top, spacing: 4) {
                ForEach(Array(tokens.enumerated()), id: \.element.id) { index, token in
                    PatchTokenView(token: token, sewn: index < sewn)
                        .frame(maxWidth: 120)
                        .frame(maxWidth: .infinity)
                }
            }
            // Two buttons sit side by side, not at the panel's far edges.
            .frame(maxWidth: CGFloat(tokens.count) * 124)
            if let nextGoal {
                Text(verbatim: nextGoal)
                    .font(Theme.ui(12, .bold))
                    .foregroundStyle(Theme.goldText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(sewn >= tokens.count ? 1 : 0)
            }
        }
        .onAppear(perform: sew)
    }

    /// After the thread grew: what the next paying length gives.
    private var nextGoal: String? {
        guard let thread = tokens.first(where: { $0.kind == .goldThread && $0.status == .earned }) else { return nil }
        let next = GoldThread.nextReward(after: thread.length)
        let pays = GoldThread.needles(at: next)
        return pays == 1 ? String(localized: "At \(next): +1 needle.")
                         : String(localized: "At \(next): +\(pays) needles.")
    }

    private func sew() {
        guard !Ads.screenshotMode else {
            sewn = tokens.count
            return
        }
        var earned = 0
        for index in tokens.indices {
            let token = tokens[index]
            let note = earned
            if token.status == .earned { earned += 1 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3 + Double(index) * 0.24) {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.55)) { sewn = index + 1 }
                if token.status == .earned {
                    Haptics.number()
                    RewardChime.sewn(note)
                } else {
                    Haptics.step()
                }
            }
        }
    }
}

struct PatchTokenView: View {
    let token: PatchToken
    let sewn: Bool

    var body: some View {
        VStack(spacing: 6) {
            button
                .frame(width: 50, height: 50)
                .scaleEffect(sewn ? 1 : (token.status == .earned ? 0.3 : 0.8))
                .rotationEffect(.degrees(sewn || token.status != .earned ? 0 : -50))
            VStack(spacing: 1) {
                Text(verbatim: title)
                    .font(Theme.ui(12, .heavy))
                    .foregroundStyle(token.status == .missed ? Theme.quiet : Theme.ink)
                Text(verbatim: detail)
                    .font(Theme.ui(12, .bold))
                    .foregroundStyle(detailColor)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.65)
        }
        .opacity(sewn ? 1 : 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(title), \(detail)"))
    }

    @ViewBuilder
    private var button: some View {
        switch token.status {
        case .earned:
            ZStack {
                Circle()
                    .fill(Theme.button)
                    .shadow(color: Theme.buttonDark, radius: 0, y: 3)
                Circle()
                    .stroke(Theme.buttonDark.opacity(0.35), lineWidth: 1.5)
                    .padding(5)
                glyph(Theme.buttonText)
            }
            .overlay(alignment: .topTrailing) {
                Sparkle()
                    .fill(Theme.card)
                    .frame(width: 12, height: 12)
                    .offset(x: -6, y: 6)
            }
        case .held:
            ZStack {
                Circle().fill(Theme.goldWash)
                Circle().stroke(Theme.button, lineWidth: 2)
                glyph(Theme.goldText)
            }
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: "pause.circle.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.button)
                    .background(Circle().fill(Theme.paper))
                    .offset(x: 4, y: 4)
            }
        case .missed:
            ZStack {
                Circle().fill(Theme.paper)
                Circle().stroke(Theme.dash, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 4]))
                glyph(Theme.dash)
            }
        }
    }

    @ViewBuilder
    private func glyph(_ color: Color) -> some View {
        switch token.kind {
        case .goldStitch:
            Image(systemName: "star.fill")
                .font(.system(size: 20, weight: .heavy))
                .foregroundStyle(color)
        case .goldThread:
            if token.status == .missed {
                Image(systemName: "scissors")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(color)
            } else {
                Text(verbatim: "\(token.length)")
                    .font(Theme.ui(20, .heavy).monospacedDigit())
                    .foregroundStyle(color)
                    .minimumScaleFactor(0.6)
            }
        case .hardPatch, .veryHardPatch:
            NeedleIcon(size: 26)
                .opacity(token.status == .missed ? 0.35 : 1)
        }
    }

    private var title: String {
        switch token.kind {
        case .goldStitch:
            return String(localized: "Gold stitch")
        case .goldThread:
            return token.status == .missed ? String(localized: "Gold thread")
                                           : String(localized: "Gold thread \(token.length)")
        case .hardPatch:
            return String(localized: "Hard patch")
        case .veryHardPatch:
            return String(localized: "Very hard patch")
        }
    }

    private var detail: String {
        switch token.status {
        case .earned:
            if token.needles == 1 { return String(localized: "+1 needle") }
            if token.needles > 1 { return String(localized: "+\(token.needles) needles") }
            return token.kind == .goldThread ? String(localized: "grew") : String(localized: "3 spools kept")
        case .held:
            return String(localized: "on hold")
        case .missed:
            switch token.reason ?? .help {
            case .spools: return String(localized: "needs 3 spools")
            case .snapped: return String(localized: "snapped at \(token.length)")
            case .help: return String(localized: "with help")
            }
        }
    }

    private var detailColor: Color {
        switch token.status {
        case .earned: return token.needles > 0 ? Theme.yarnDark : Theme.goldText
        case .held: return Theme.goldText
        case .missed: return Theme.quiet
        }
    }
}

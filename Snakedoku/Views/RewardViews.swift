import SwiftUI

/// Rewards should feel like rewards (1.3.1). Needles that arrive get a moment of
/// their own: a burst with the count, a short chime and a success tap, then the
/// needles fly down to the needle button, whose number counts up.
struct NeedleReward: Identifiable, Equatable {
    let id = UUID()
    let amount: Int
}

enum RewardChime {
    /// A rising four-note figure, the same voice as the patch tunes.
    static func play() {
        Sound.shared.sequence([(midi: 76, delay: 0), (midi: 79, delay: 0.08),
                               (midi: 84, delay: 0.16), (midi: 88, delay: 0.27)])
    }
}

/// Full-screen burst over the board. Taps pass through; it clears itself.
struct NeedleRewardBurst: View {
    let reward: NeedleReward
    var onDone: () -> Void

    @State private var shown: CGFloat = 0
    @State private var flying = false

    private var needles: Int { min(max(reward.amount, 1), 8) }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.opacity(0.32 * shown).ignoresSafeArea()
                VStack(spacing: 10) {
                    ZStack {
                        ForEach(0..<12, id: \.self) { i in
                            Capsule()
                                .fill(Theme.button)
                                .frame(width: 6, height: 22)
                                .offset(y: -64 - 26 * shown)
                                .rotationEffect(.degrees(Double(i) * 30))
                                .opacity(flying ? 0 : Double(shown))
                        }
                        Circle()
                            .fill(Theme.paper)
                            .frame(width: 112, height: 112)
                            .overlay(Circle().stroke(Theme.button, lineWidth: 4))
                            .opacity(flying ? 0 : 1)
                        ForEach(0..<needles, id: \.self) { i in
                            NeedleIcon(size: 46)
                                .rotationEffect(.degrees(Double(i) * 28 - Double(needles - 1) * 14))
                                .offset(x: CGFloat(i) * 12 - CGFloat(needles - 1) * 6)
                                .offset(flying ? flight(i, in: geo.size) : .zero)
                                .scaleEffect(flying ? 0.5 : 1)
                                .opacity(flying ? 0 : 1)
                        }
                    }
                    .frame(height: 170)
                    Text(verbatim: "+\(reward.amount)")
                        .font(Theme.title(48))
                        .foregroundStyle(Theme.ink)
                    Text("Into the needle box")
                        .font(Theme.ui(15, .heavy))
                        .foregroundStyle(Theme.yarnDark)
                }
                .padding(.horizontal, 34)
                .padding(.top, 6)
                .padding(.bottom, 24)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(Theme.button.opacity(0.6), lineWidth: 2))
                .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
                .opacity(flying ? 0 : 1)
                .scaleEffect(0.55 + 0.45 * shown)
                .opacity(Double(shown))
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("+\(reward.amount) needles"))
        .onAppear(perform: run)
    }

    /// Down toward the needle button under the board, spread a little.
    private func flight(_ i: Int, in size: CGSize) -> CGSize {
        CGSize(width: CGFloat(i - needles / 2) * 10, height: size.height * 0.38)
    }

    private func run() {
        // CI screenshots: hold the burst at its peak.
        guard !Ads.screenshotMode else {
            shown = 1
            return
        }
        Haptics.solved()
        RewardChime.play()
        withAnimation(.spring(response: 0.42, dampingFraction: 0.58)) { shown = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.05) {
            withAnimation(.easeIn(duration: 0.45)) { flying = true }
            Haptics.step()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.55) {
            withAnimation(.easeOut(duration: 0.2)) { shown = 0 }
            onDone()
        }
    }
}

/// The needles a card hands out (a chapter's 3, a finished set's 5): the label pops
/// in a moment after the card, with the chime and a tap, instead of sitting there.
struct NeedleRewardBadge: View {
    let text: LocalizedStringKey
    var compact = false

    @State private var shown = false

    var body: some View {
        HStack(spacing: 6) {
            NeedleIcon(size: compact ? 16 : 22)
            Text(text)
                .font(Theme.ui(compact ? 12 : 15, .heavy))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, compact ? 8 : 12)
        .padding(.vertical, compact ? 3 : 6)
        .background(Theme.button.opacity(0.22), in: Capsule())
        .overlay(Capsule().stroke(Theme.button, lineWidth: compact ? 1.5 : 2))
        .scaleEffect(shown ? 1 : 0.4)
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

import SwiftUI

/// 1.5: the gold thread, tacks and the first hard patch. Same paper, card and gold
/// as the boss badge and the gold stitch; nothing here brings a new look.
extension Theme {
    static let goldText = Color(hex: 0x7A4F12)
    static let goldWash = Color(hex: 0xFBEFD6)
}

/// "★ Gold thread 4" — on the home screen and over the board, from length 3.
struct GoldThreadChip: View {
    let text: String
    var snapped = false
    /// Home header: shorter, so the chapter quilt keeps its size.
    var compact = false

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: snapped ? "star.slash" : "star.fill")
                .font(.system(size: compact ? 10 : 12, weight: .bold))
                .foregroundStyle(snapped ? Theme.quiet : Theme.button)
            Text(verbatim: text)
                .font(Theme.ui(compact ? 12 : 13, .heavy))
                .foregroundStyle(snapped ? Theme.quiet : Theme.goldText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, compact ? 10 : 12)
        .frame(height: compact ? 22 : 30)
        .background(snapped ? Theme.card : Theme.goldWash, in: Capsule())
        .overlay(Capsule().stroke(snapped ? Theme.grid : Theme.button, lineWidth: 1.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: text))
    }
}

/// Under "Patch stitched": the thread just grew. Five knots up to this length, the
/// reward knot as a star, and what it paid or what the next goal pays.
struct GoldThreadCard: View {
    let step: GoldThreadStep

    private var knots: [Int] {
        let last = step.after
        return Array(max(1, last - 4)...last)
    }

    private var line: String {
        let next = GoldThread.nextReward(after: step.after)
        if step.needles == 1 {
            return String(localized: "+1 needle added to your box. Next goal: \(next).")
        }
        if step.needles > 1 {
            return String(localized: "+\(step.needles) needles added to your box. Next goal: \(next).")
        }
        let pays = GoldThread.needles(at: next)
        return pays == 1 ? String(localized: "At \(next): +1 needle.")
                         : String(localized: "At \(next): +\(pays) needles.")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("Gold thread \(step.after)")
                    .font(Theme.title(17))
                    .foregroundStyle(Theme.buttonText)
                    .lineLimit(1)
                    .fixedSize()
                ZStack {
                    Rectangle().fill(Theme.button).frame(height: 3).padding(.horizontal, 10)
                    HStack {
                        ForEach(Array(knots.enumerated()), id: \.offset) { index, length in
                            if index > 0 { Spacer(minLength: 0) }
                            knot(length)
                        }
                    }
                }
            }
            Text(verbatim: line)
                .font(Theme.ui(13, .bold))
                .foregroundStyle(Theme.goldText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.goldWash, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.button.opacity(0.7), lineWidth: 1.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(String(localized: "Gold thread \(step.after)")). \(line)"))
    }

    private func knot(_ length: Int) -> some View {
        ZStack {
            Circle().fill(Theme.button)
                .shadow(color: Theme.buttonDark, radius: 0, y: 2)
            if length == step.after && step.needles > 0 {
                Image(systemName: "star.fill")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundStyle(Theme.card)
            } else {
                Text(verbatim: "\(length)")
                    .font(Theme.ui(12, .heavy).monospacedDigit())
                    .foregroundStyle(Theme.buttonText)
                    .minimumScaleFactor(0.6)
            }
        }
        .frame(width: 26, height: 26)
    }
}

/// The patch was finished with help: the thread neither grew nor snapped (1.5.1).
struct GoldThreadHeldLine: View {
    let length: Int

    var body: some View {
        Label {
            Text("Gold thread holds at \(length): patches finished with help don't lengthen it.")
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "pause.circle.fill").foregroundStyle(Theme.button)
        }
        .font(Theme.ui(13, .heavy))
        .foregroundStyle(Theme.goldText)
        .multilineTextAlignment(.leading)
    }
}

/// Once ever, at the first needle that costs a gold stitch (1.5.1): help is fine, it just
/// doesn't count for gold. Same card as the tangle tip and the gold thread intro.
struct NeedleTipCard: View {
    /// The gold thread on show over this level, or 0.
    let thread: Int
    let onOK: () -> Void
    @EnvironmentObject var progress: ProgressStore

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ArtView.kittenPeek(accessory: progress.equipped(.kitten))
                .frame(width: 44, height: 34)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text("A needle helps")
                        .font(Theme.ui(14, .heavy))
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 4)
                    Button("OK", action: onOK)
                        .font(Theme.ui(14, .heavy))
                        .foregroundStyle(Theme.sewn)
                }
                Text("A patch finished with a needle gets no gold stitch and pays no needles.")
                    .font(Theme.ui(13, .regular))
                    .foregroundStyle(Theme.quiet)
                    .fixedSize(horizontal: false, vertical: true)
                if thread >= GoldThread.showFrom {
                    Label {
                        Text("Your gold thread won't snap: it waits at \(thread).")
                    } icon: {
                        Image(systemName: "star.fill").foregroundStyle(Theme.button)
                    }
                    .font(Theme.ui(13, .heavy))
                    .foregroundStyle(Theme.goldText)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(12)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.grid, lineWidth: 1.5))
        .shadow(color: Theme.ink.opacity(0.12), radius: 8, y: 3)
    }
}

/// Once, when the thread first reaches 2: what it is, before it shows anywhere.
struct GoldThreadIntro: View {
    let onOK: () -> Void
    @EnvironmentObject var progress: ProgressStore

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ArtView.kittenPeek(accessory: progress.equipped(.kitten))
                .frame(width: 44, height: 34)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Gold thread started")
                        .font(Theme.ui(14, .heavy))
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 4)
                    Button("OK", action: onOK)
                        .font(Theme.ui(14, .heavy))
                        .foregroundStyle(Theme.sewn)
                }
                Text("Two patches in a row with all 3 spools and no needle. Keep going and the thread grows; lose a spool and it snaps.")
                    .font(Theme.ui(13, .regular))
                    .foregroundStyle(Theme.quiet)
                    .fixedSize(horizontal: false, vertical: true)
                Label {
                    Text("At 3: +1 needle · at 5: +2 needles")
                } icon: {
                    Image(systemName: "star.fill").foregroundStyle(Theme.button)
                }
                .font(Theme.ui(13, .heavy))
                .foregroundStyle(Theme.goldText)
            }
        }
        .padding(12)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.grid, lineWidth: 1.5))
        .shadow(color: Theme.ink.opacity(0.12), radius: 8, y: 3)
    }
}

/// This week on the daily card, Monday first: stitched days, tacked days, today.
struct WeekThread: View {
    enum Mark { case stitched, tacked, today, open }
    let marks: [Mark]
    var dot: CGFloat = 10

    var body: some View {
        ZStack {
            Rectangle().fill(Theme.grid).frame(height: 2).padding(.horizontal, 4)
            HStack(spacing: 0) {
                ForEach(Array(marks.enumerated()), id: \.offset) { index, mark in
                    if index > 0 { Spacer(minLength: 0) }
                    view(for: mark)
                }
            }
        }
        .frame(width: 120, height: dot)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func view(for mark: Mark) -> some View {
        switch mark {
        case .stitched:
            Circle().fill(Theme.yarn).frame(width: dot, height: dot)
        case .tacked:
            Circle().stroke(Theme.sageDark, style: StrokeStyle(lineWidth: 2, dash: [2, 2]))
                .background(Circle().fill(Theme.card))
                .frame(width: dot, height: dot)
        case .today:
            Circle().stroke(Theme.yarn, lineWidth: 2)
                .background(Circle().fill(Theme.card))
                .frame(width: dot, height: dot)
        case .open:
            Circle().fill(Theme.grid).frame(width: dot - 4, height: dot - 4)
                .frame(width: dot, height: dot)
        }
    }

    /// The current week (UTC days, like the daily patch) from the player's results.
    static func marks(daily: [String: DailyResult], tacked: Set<String>, today: Date = Date()) -> [Mark] {
        var calendar = PackStore.dailyCalendar
        calendar.firstWeekday = 2
        guard let start = calendar.dateInterval(of: .weekOfYear, for: today)?.start else { return [] }
        let todayKey = PackStore.dayKey(today)
        return (0..<7).map { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return .open }
            let key = PackStore.dayKey(day)
            if let result = daily[key], !result.isLate { return .stitched }
            if tacked.contains(key) { return .tacked }
            if key == todayKey { return .today }
            return .open
        }
    }
}

/// "1 tack" (teyel): holds the daily streak over a missed day. Sage, like the tacked day on the week thread.
struct TackPill: View {
    let text: String

    var body: some View {
        HStack(spacing: 5) {
            // A basting stitch: three dashes. Not a pin (pins are the badges) or a spool (lives).
            HStack(spacing: 2) {
                ForEach(0..<3, id: \.self) { _ in
                    Capsule().frame(width: 4, height: 2)
                }
            }
            Text(verbatim: text)
                .lineLimit(1)
                .fixedSize()
        }
        .font(Theme.ui(11, .heavy))
        .foregroundStyle(Theme.sageDark)
        .padding(.horizontal, 8)
        .frame(height: 24)
        .background(Theme.sage.opacity(0.18), in: Capsule())
    }

    static func count(_ n: Int) -> String {
        n == 1 ? String(localized: "1 tack") : String(localized: "\(n) tacks")
    }
}

/// Once, before the first hard patch: it is coming, there is no timer, and what it pays.
struct HardIntroSheet: View {
    let bonusNeedles: Int
    let onStart: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle().fill(Theme.goldWash)
                Circle().stroke(Theme.button, lineWidth: 2)
                Image(systemName: "star.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(Theme.button)
            }
            .frame(width: 52, height: 52)
            Text("Hard patches are here")
                .font(Theme.title(26))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text("Every 10th patch is a hard one. There is no timer, so take your time. The first time you finish one without a needle:")
                .font(Theme.ui(14, .bold))
                .foregroundStyle(Theme.quiet)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                tile {
                    NeedleIcon(size: 20)
                    Text(verbatim: bonusNeedles == 1 ? String(localized: "+1 needle") : String(localized: "+\(bonusNeedles) needles"))
                }
                tile {
                    Image(systemName: "star.fill").foregroundStyle(Theme.button)
                    Text("Gold stitch")
                }
            }
            Button("Got it, start", action: onStart)
                .buttonStyle(PrimaryButtonStyle(height: 54))
            Text("This card shows only before the first hard patch.")
                .font(Theme.ui(12, .bold))
                .foregroundStyle(Theme.quiet)
                .multilineTextAlignment(.center)
        }
    }

    private func tile<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 8) { content() }
            .font(Theme.ui(15, .heavy))
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.grid, lineWidth: 1))
    }
}

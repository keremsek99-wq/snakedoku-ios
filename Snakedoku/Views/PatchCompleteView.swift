import SwiftUI

/// After a level: the line has become a fabric patch with its own tune.
struct PatchCompleteView: View {
    let session: Session
    let level: Int
    let design: PatchDesign
    let seconds: Int
    let hints: Int
    /// Finished with all three spools: the patch gets a gold stitch (levels only).
    var flawless = false
    /// A missed day stitched later from the album: no leaderboard, no streak (1.3).
    var late = false
    /// Finished with all spools but with help, so no gold stitch (1.5.1).
    var assisted = false
    /// What this finish did to the gold thread (1.5; levels only).
    var goldThread: GoldThreadStep? = nil
    let onNext: () -> Void
    let onDone: () -> Void
    let onReplayTune: () -> Void

    @EnvironmentObject var progress: ProgressStore
    @ObservedObject var store = Store.shared
    @State var showNoAds = false
    @State var noAdsSource = "patch"
    @State var offerNoAds = false
    @State var offerReminder = false
    @State var landed = false

    /// The chapter screen follows a chapter's last patch and shows the new pieces there.
    private var holdsSewingForChapter: Bool { !isDaily && Chapter.isLastPatch(level) }

    private var isDaily: Bool {
        if case .daily = session { return true }
        return false
    }

    private var chapter: Chapter { Chapter(level: level) }

    private var kicker: String {
        if case .daily(let key) = session {
            let day = PackStore.displayDay(key, wide: false)
            return (late ? String(localized: "Daily patch · \(day)") : String(localized: "Today's patch · \(day)")).kicker
        }
        return String(localized: "Level \(level) · Patch \(Chapter.slot(of: level) + 1) of \(Chapter.size)").kicker
    }

    private var dayKey: String {
        if case .daily(let key) = session { return key }
        return PackStore.dayKey(Date())
    }

    private var month: MonthQuilt { MonthQuilt(dayKey: dayKey) ?? MonthQuilt(date: Date()) }

    private var monthLine: String {
        let streak = progress.streak()
        let days = String(localized: "\(month.stitched(in: progress.data.daily)) of \(month.dayCount()) days this month")
        return streak > 1 ? "\(days) · \(String(localized: "\(streak)-day streak"))" : days
    }

    private var time: String { String(format: "%d:%02d", seconds / 60, seconds % 60) }

    private var hintText: String {
        switch hints {
        case 0: return String(localized: "no needles")
        case 1: return String(localized: "1 needle")
        default: return String(localized: "\(hints) needles")
        }
    }

    var body: some View {
        GeometryReader { geo in
            let side = isDaily ? min(geo.size.width - 120, geo.size.height * 0.3, 250)
                               : min(geo.size.width - 100, geo.size.height * 0.4, 300)
            VStack(spacing: 0) {
                // The middle scrolls on short screens; Share and Next always stay in view (1.3).
                ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                Text(kicker)
                    .font(Theme.ui(13, .heavy))
                    .tracking(1.4)
                    .foregroundStyle(Theme.quiet)
                    .padding(.top, 24)
                Text("Patch stitched")
                    .font(Theme.title(34))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 4)

                patchCard(side: side)
                    .padding(.top, 22)

                Button(action: onReplayTune) {
                    Label("Play this patch's tune", systemImage: "music.note")
                        .font(Theme.ui(14, .bold))
                        .foregroundStyle(Theme.yarnDark)
                }
                .buttonStyle(.plain)
                .padding(.top, 34)

                if isDaily {
                    Text("\(time) · \(hintText)")
                        .font(Theme.ui(18, .heavy).monospacedDigit())
                        .foregroundStyle(Theme.ink)
                        .padding(.top, 12)
                    dailyLine
                        .padding(.top, 4)
                    MonthQuiltView(month: month, results: progress.data.daily, todayKey: dayKey, cell: 22, gap: 3)
                        .padding(.top, 10)
                    if offerReminder {
                        reminderCard.padding(.top, 10)
                    } else if !late {
                        Button {
                            GameCenter.shared.showDailyBoard()
                        } label: {
                            Label("Today's leaderboard", systemImage: "trophy")
                                .font(Theme.ui(14, .bold))
                                .foregroundStyle(Theme.sewn)
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 10)
                    }
                } else {
                    spoolLine.padding(.top, 10)
                    if let step = goldThread, step.grew, step.after >= GoldThread.showFrom {
                        GoldThreadCard(step: step)
                            .padding(.horizontal, 24)
                            .padding(.top, 10)
                    } else if let step = goldThread, step.held, step.before >= GoldThread.showFrom {
                        GoldThreadHeldLine(length: step.before)
                            .padding(.top, 8)
                    } else if let step = goldThread, step.snapped {
                        Label {
                            Text("Gold thread snapped at \(step.before)")
                        } icon: {
                            Image(systemName: "star.slash")
                        }
                        .font(Theme.ui(13, .heavy))
                        .foregroundStyle(Theme.goldText)
                        .padding(.top, 8)
                    }
                    strip.padding(.top, 12)
                    if offerNoAds && !store.noAds {
                        noAdsCard.padding(.top, 12)
                    } else if level >= AdPolicy.firstInterstitialLevel && !store.noAds {
                        Button("Remove ads") {
                            noAdsSource = "patch"
                            showNoAds = true
                        }
                        .font(Theme.ui(13, .bold))
                        .foregroundStyle(Theme.quiet)
                        .padding(.top, 10)
                    }
                }

                if !progress.newSewing.isEmpty && !holdsSewingForChapter {
                    SewingRewardCard()
                        .padding(.top, 12)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }

                }
                .frame(width: geo.size.width)
                .padding(.bottom, 12)
                }
                .scrollBounceBehavior(.basedOnSize)

                HStack(spacing: 12) {
                    shareButton
                    Button(isDaily ? "Done" as LocalizedStringKey : "Next level", action: isDaily ? onDone : onNext)
                        .buttonStyle(PrimaryButtonStyle())
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
            }
            .frame(width: geo.size.width)
        }
        .background(Theme.paper.ignoresSafeArea())
        .sheet(isPresented: $showNoAds) { NoAdsView(source: noAdsSource) }
        .onDisappear {
            // Pieces are announced on one screen only; a chapter's last patch hands them to the chapter screen.
            if !progress.newSewing.isEmpty && !holdsSewingForChapter { progress.newSewing = SewingUpdate() }
            // So is a new tack (1.5): reopening today's patch shows the streak, not "+1 tack" again.
            if isDaily { progress.newTeyels = 0 }
        }
        .onAppear {
            if isDaily && !late {
                // 1.3.1: the reminder question lives under the home daily card only.
                Reminders.reschedule(progress)
            }
            // Once, right after the player's third interstitial; not when a new sewing
            // piece already takes the space under the quilt row.
            if !isDaily, !store.noAds, level >= AdPolicy.firstInterstitialLevel,
               progress.newSewing.isEmpty, NoAdsOffer.isDue {
                offerNoAds = true
                NoAdsOffer.markOffered()
                Track.offerShown("noads", source: "patch")
            }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7).delay(0.2)) { landed = true }
        }
    }

    /// The daily's month line. On a streak milestone (7, 30, every 100) or a new tack it
    /// becomes the month count plus a gold pill (1.5).
    @ViewBuilder
    private var dailyLine: some View {
        let streak = progress.streak()
        let tacks = late ? 0 : progress.newTeyels
        if !late && (StreakMilestone.isMilestone(streak) || tacks > 0) {
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Text("\(month.stitched(in: progress.data.daily)) of \(month.dayCount()) days this month")
                        .font(Theme.ui(13, .bold))
                        .foregroundStyle(Theme.quiet)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Label {
                        Text(verbatim: milestoneText(streak: streak, tacks: tacks))
                    } icon: {
                        Image(systemName: "star.fill").foregroundStyle(Theme.button)
                    }
                    .font(Theme.ui(13, .heavy))
                    .foregroundStyle(Theme.goldText)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(Theme.goldWash, in: Capsule())
                    .overlay(Capsule().stroke(Theme.button, lineWidth: 1.5))
                }
                if tacks > 0 {
                    Text("A tack keeps your streak if you miss a day.")
                        .font(Theme.ui(12, .bold))
                        .foregroundStyle(Theme.sageDark)
                }
            }
        } else {
            Text(monthLine)
                .font(Theme.ui(14, .bold))
                .foregroundStyle(Theme.quiet)
        }
    }

    private func milestoneText(streak: Int, tacks: Int) -> String {
        let days = String(localized: "\(streak)-day streak")
        guard tacks > 0 else { return days }
        let added = tacks == 1 ? String(localized: "+1 tack") : String(localized: "+\(tacks) tacks")
        return "\(days) · \(added)"
    }

    /// What the spools were for: a gold stitch, or how to earn one.
    @ViewBuilder
    private var spoolLine: some View {
        if flawless {
            Label("Flawless: all 3 spools. A gold stitch for the quilt.", systemImage: "sparkles")
                .font(Theme.ui(14, .heavy))
                .foregroundStyle(Theme.buttonDark)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 28)
        } else if assisted {
            Text("Stitched with help: no gold stitch this time.")
                .font(Theme.ui(13, .bold))
                .foregroundStyle(Theme.quiet)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 28)
        } else {
            Text("Finish with all 3 spools for a gold stitch.")
                .font(Theme.ui(13, .bold))
                .foregroundStyle(Theme.quiet)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 28)
        }
    }

    /// The one-time "Remove ads" offer, in place of the small link.
    private var noAdsCard: some View {
        HStack(spacing: 12) {
            ArtView.nine()
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("Stitch without interruptions")
                    .font(Theme.ui(14, .heavy))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text("No ads between levels. Free needle boxes.")
                    .font(Theme.ui(12, .bold))
                    .foregroundStyle(Theme.quiet)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Button("Remove ads") {
                noAdsSource = "offer"
                showNoAds = true
            }
            .font(Theme.ui(13, .heavy))
            .foregroundStyle(Theme.sewn)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.grid, lineWidth: 1.5))
        .padding(.horizontal, 28)
    }

    /// Asked once, after the first daily patch: a soft question before iOS asks.
    private var reminderCard: some View {
        HStack(spacing: 10) {
            Image(systemName: "bell")
                .foregroundStyle(Theme.yarnDark)
            Text("Remind me when tomorrow's patch is ready?")
                .font(Theme.ui(13, .bold))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button("Yes") {
                Track.reminderAnswered(accepted: true)
                Reminders.enable(progress) { _ in
                    withAnimation { offerReminder = false }
                }
            }
            .font(Theme.ui(13, .heavy))
            .foregroundStyle(Theme.sewn)
            Button("No") {
                Track.reminderAnswered(accepted: false)
                Reminders.markAsked()
                withAnimation { offerReminder = false }
            }
            .font(Theme.ui(13, .bold))
            .foregroundStyle(Theme.quiet)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, 28)
    }

    private func patchCard(side: CGFloat) -> some View {
        PatchView(design: design, buttons: true)
            .frame(width: side, height: side)
            .goldStitch(flawless, size: side)
            .padding(12)
            .background(Theme.thread, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Theme.dash, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
            )
            .rotationEffect(.degrees(-2))
            .overlay(alignment: .bottomTrailing) {
                ArtView.purlHappy(yarn: progress.yarn, needle: progress.equipped(.needle))
                    .frame(width: 96, height: 72)
                    .offset(x: 22, y: 40)
            }
    }

    /// Six slots of the chapter quilt around the new patch.
    private var strip: some View {
        let slot = Chapter.slot(of: level)
        let start = max(0, min(slot - 3, Chapter.size - 6))
        return HStack(spacing: 6) {
            ForEach(start..<(start + 6), id: \.self) { i in
                let n = chapter.firstLevel + i
                if n <= level, let patch = PatchDesign.forLevel(n) {
                    PatchView(design: patch)
                        .frame(width: 40, height: 40)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                        .goldStitch(n == level ? flawless : progress.isFlawless(n), size: 40, radius: 5)
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(n == level ? Theme.yarn : .clear, lineWidth: 3))
                        .scaleEffect(n == level && !landed ? 1.6 : 1)
                        .zIndex(n == level ? 1 : 0)
                } else {
                    RoundedRectangle(cornerRadius: 5)
                        .stroke(Theme.dash, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                        .frame(width: 40, height: 40)
                }
            }
        }
        .padding(10)
        .background(Theme.linenDeep, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Quilt row with the new patch")
    }

    private var shareText: String {
        let tagline = String(localized: "One thread. Every hole. Buttons in order.")
        let link = AppLinks.appStore.absoluteString
        if case .daily(let key) = session {
            let title = late ? "Purl · \(PackStore.displayDay(key))" : String(localized: "Purl · today's patch")
            return "\(title)\n\(time) · \(hintText)\n\(tagline)\n\(link)"
        }
        return "\(String(localized: "Purl · Level \(level)")) · \(chapter.title)\n\(tagline)\n\(link)"
    }

    private var shareButton: some View {
        PatchShareButton(design: design, kicker: kicker,
                         line: isDaily ? "\(time) · \(hintText) · \(monthLine)" : chapter.title,
                         text: shareText)
    }
}

/// Shares a patch as a picture with a line of text; the picture is drawn when the button appears.
struct PatchShareButton: View {
    let design: PatchDesign
    let kicker: String
    let line: String
    let text: String
    @EnvironmentObject private var progress: ProgressStore
    @State private var image: Image? = nil

    var body: some View {
        let label = Image(systemName: "square.and.arrow.up")
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(Theme.ink)
            .frame(width: 64, height: 64)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.grid, lineWidth: 2))
        Group {
            if let image {
                ShareLink(item: image, subject: Text("Purl"), message: Text(text),
                          preview: SharePreview("Purl patch", image: image)) {
                    label
                }
            } else {
                ShareLink(item: text) { label }
            }
        }
        .accessibilityLabel("Share patch")
        // Opening the share sheet finds a secret pin.
        .simultaneousGesture(TapGesture().onEnded { progress.award(Badges.showOff) })
        .onAppear(perform: render)
    }

    @MainActor
    private func render() {
        guard image == nil else { return }
        let renderer = ImageRenderer(content: ShareCard(design: design, kicker: kicker, line: line))
        renderer.scale = 3
        if let picture = renderer.uiImage {
            image = Image(uiImage: picture)
        }
    }
}

/// The picture that goes out when a player shares a patch.
struct ShareCard: View {
    let design: PatchDesign
    let kicker: String
    let line: String

    var body: some View {
        VStack(spacing: 14) {
            Text("Purl")
                .font(Theme.title(34))
                .foregroundStyle(Theme.yarnDark)
            Text(kicker)
                .font(Theme.ui(13, .heavy))
                .tracking(1.4)
                .foregroundStyle(Theme.quiet)
            PatchView(design: design)
                .frame(width: 280, height: 280)
                .padding(12)
                .background(Theme.thread, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            Text(line)
                .font(Theme.ui(16, .bold))
                .foregroundStyle(Theme.ink)
            Text("One thread. Every hole. Buttons in order.")
                .font(Theme.ui(13, .regular))
                .foregroundStyle(Theme.quiet)
        }
        .padding(28)
        .frame(width: 380)
        .background(Theme.paper)
    }
}

/// The 24th patch: the chapter quilt is finished.
struct ChapterCompleteView: View {
    let chapter: Chapter
    let onContinue: () -> Void

    @EnvironmentObject private var progress: ProgressStore

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Text(String(localized: "Chapter \(chapter.number) complete").kicker)
                    .font(Theme.ui(13, .heavy))
                    .tracking(1.4)
                    .foregroundStyle(Theme.quiet)
                    .padding(.top, 28)
                Text(chapter.title)
                    .font(Theme.title(32))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 4)

                QuiltView(chapter: chapter, nextLevel: chapter.lastLevel + 1, cell: 46, gap: 5,
                          flawless: progress.data.flawless)
                    .overlay(alignment: .top) {
                        ArtView.kitten(asleep: true, withYarn: false, accessory: progress.equipped(.kitten))
                            .frame(width: 96, height: 96)
                            .offset(y: -58)
                    }
                    .padding(.top, 64)

                HStack(alignment: .center, spacing: 12) {
                    ArtView.nine()
                        .frame(width: 84, height: 84)
                    VStack(alignment: .leading, spacing: 6) {
                        NeedleRewardBadge(text: "+\(ProgressData.needlesPerChapter) needles")
                        if let yarn = Yarn.earned(by: chapter.number) {
                            HStack(spacing: 6) {
                                SpoolIcon(full: true, size: 20, yarn: yarn)
                                Text("New yarn: \(yarn.displayName)")
                                    .font(Theme.ui(15, .heavy))
                                    .foregroundStyle(yarn.dark)
                            }
                        }
                        Text("Next: \(chapter.next.title)")
                            .font(Theme.ui(15, .bold))
                            .foregroundStyle(Theme.quiet)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 32)
                .padding(.top, 18)

                if !progress.newSewing.isEmpty {
                    SewingRewardCard()
                        .padding(.top, 16)
                }

                Button("Start the next quilt", action: onContinue)
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    .padding(.bottom, 24)
            }
            .frame(maxWidth: .infinity)
        }
        .background(Theme.paper.ignoresSafeArea())
        .onDisappear {
            if !progress.newSewing.isEmpty { progress.newSewing = SewingUpdate() }
        }
    }
}

/// New sewing box pieces from the last level or daily patch (1.2), with Wear and Later.
/// Backfilled pieces never show here.
struct SewingRewardCard: View {
    @EnvironmentObject private var progress: ProgressStore

    var body: some View {
        let update = progress.newSewing
        let first = update.items.first
        return HStack(spacing: 10) {
            if let first {
                SewingIcon(item: first).frame(width: 40, height: 40)
            } else {
                Image(systemName: "gift").foregroundStyle(Theme.yarnDark).frame(width: 40, height: 40)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("New in the sewing box")
                    .font(Theme.ui(11, .heavy))
                    .foregroundStyle(Theme.quiet)
                if let first {
                    Text(update.items.count == 1 ? first.displayName : String(localized: "\(update.items.count) new pieces"))
                        .font(Theme.ui(14, .heavy))
                        .foregroundStyle(Theme.ink)
                }
                if update.bonusNeedles > 0 {
                    NeedleRewardBadge(text: "+\(update.bonusNeedles) needles · set complete", compact: true)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            if let first, update.items.count == 1, first.slot.isWearable {
                Button("Wear") {
                    progress.equip(first, in: first.slot)
                    Track.collectionEquipped(first.id)
                    withAnimation { progress.newSewing = SewingUpdate() }
                }
                .font(Theme.ui(13, .heavy))
                .foregroundStyle(Theme.sewn)
            }
            Button("Later") {
                withAnimation { progress.newSewing = SewingUpdate() }
            }
            .font(Theme.ui(13, .bold))
            .foregroundStyle(Theme.quiet)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, 28)
        .onAppear { Track.collectionUnlocked(update.items.map(\.id)) }
    }
}

import SwiftUI

enum Route: Hashable {
    case daily(String)
    case dailyScene(String, DebugScene)
    case level(Int)
    case scene(Int, DebugScene)
    case album
    case threads
    case sewingBox
    case noAds
    case needleShop
    case pins
}

/// Links from outside the app, such as the App Store In-App Event's Open button.
/// purlyarn://sewing-box opens Nine's sewing box.
enum DeepLink {
    static let scheme = "purlyarn"

    static func route(for url: URL) -> Route? {
        guard url.scheme?.lowercased() == scheme else { return nil }
        switch url.host?.lowercased() {
        case "sewing-box": return .sewingBox
        case "pins": return .pins
        case "album": return .album
        default: return nil
        }
    }
}

/// Home is Nine's wall: this chapter's quilt and one big button to keep stitching.
struct HomeView: View {
    @EnvironmentObject private var progress: ProgressStore
    @State private var routes: [Route]
    @State private var showSettings = false
    @State private var showPrologue: Bool
    @State private var checkedPrologue = false
    @State private var kittenAwake = false
    @State private var showReminderAsk = false
    /// Tacks that held the streak this visit (1.5), for one line on the daily card.
    @State private var tacksUsed = 0
    @Environment(\.scenePhase) private var scenePhase

    init(initialRoutes: [Route] = [], prologue: Bool = false, settings: Bool = false) {
        _routes = State(initialValue: initialRoutes)
        _showPrologue = State(initialValue: prologue)
        _showSettings = State(initialValue: settings)
    }

    private var todayKey: String { PackStore.dayKey(Date()) }
    private var nextLevel: Int { progress.data.level }
    private var chapter: Chapter { Chapter(level: nextLevel) }
    private var stitched: Int { max(0, min(Chapter.size, nextLevel - chapter.firstLevel)) }

    /// One note for players whose earlier progress already earned pieces (1.2 upgrade).
    private var waitingCard: some View {
        let update = progress.waitingInBox
        return HStack(spacing: 10) {
            if let first = update.items.first {
                SewingIcon(item: first).frame(width: 40, height: 40)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("New: Nine's sewing box")
                    .font(Theme.ui(11, .heavy))
                    .foregroundStyle(Theme.quiet)
                Text("\(update.items.count) pieces are waiting for you")
                    .font(Theme.ui(14, .heavy))
                    .foregroundStyle(Theme.ink)
                if update.bonusNeedles > 0 {
                    NeedleRewardBadge(text: "+\(update.bonusNeedles) needles · set complete", compact: true)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            Button("Open") {
                routes.append(.threads)
            }
            .font(Theme.ui(13, .heavy))
            .foregroundStyle(Theme.sewn)
            Button {
                withAnimation { progress.waitingInBox = SewingUpdate() }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.quiet)
                    .frame(width: 28, height: 28)
            }
            .accessibilityLabel(Text("Close"))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, 24)
    }

    var body: some View {
        NavigationStack(path: $routes) {
            GeometryReader { geo in
            ScrollView {
                VStack(spacing: 0) {
                    topBar
                    dailyCard
                        .padding(.horizontal, 24)
                        .padding(.top, 12)
                    if showReminderAsk {
                        reminderAsk
                            .padding(.horizontal, 24)
                            .padding(.top, 8)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    header
                    // The week row (1.5) takes ~32 pt; the quilt gives it back so "Stitch" stays on a small phone's screen.
                    quilt(cell: HomeView.quiltCell(for: geo.size.height - (showsWeek ? 32 : 0)))
                    if progress.sewingComplete {
                        // Signed under the quilt's right corner, like a finished piece.
                        NineSignature()
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .padding(.horizontal, 44)
                            .padding(.top, 6)
                    }
                    progressLine
                    if !progress.waitingInBox.isEmpty {
                        waitingCard
                            .padding(.top, 14)
                            .transition(.opacity)
                    }
                    Button("Stitch · Level \(nextLevel)") {
                        routes.append(.level(nextLevel))
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.horizontal, 24)
                    .padding(.top, 18)
                    HStack(spacing: 12) {
                        Button {
                            routes.append(.album)
                        } label: {
                            Label("Album", systemImage: "square.grid.2x2")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        Button {
                            // New pins and nothing new in the box: straight to the pincushion.
                            let pinsFirst = !progress.unseenBadges.isEmpty && progress.unseenSewing.isEmpty
                            routes.append(pinsFirst ? .pins : .threads)
                        } label: {
                            HStack(spacing: 8) {
                                SpoolIcon(full: true, size: 22, yarn: progress.yarn)
                                Text("Sewing box")
                                // The waiting card already says it; one signal at a time.
                                if !progress.unseenSewing.isEmpty && progress.waitingInBox.isEmpty {
                                    Circle().fill(Theme.rose).frame(width: 9, height: 9)
                                        .accessibilityLabel(Text("\(progress.unseenSewing.count) new pieces"))
                                } else if !progress.unseenBadges.isEmpty {
                                    Circle().fill(Theme.rose).frame(width: 9, height: 9)
                                        .accessibilityLabel(Text("\(progress.unseenBadges.count) new pins"))
                                }
                            }
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 14)
                    .padding(.bottom, 24)
                }
            }
            }
            .background(Theme.paper.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .daily(let key):
                    GameView(session: .daily(key: key))
                case .dailyScene(let key, let scene):
                    GameView(session: .daily(key: key), debugScene: scene)
                case .level(let n):
                    GameView(session: .levels, startLevel: n)
                case .scene(let n, let scene):
                    GameView(session: .levels, startLevel: n, debugScene: scene)
                case .album:
                    AlbumView()
                case .threads:
                    ThreadsView()
                case .sewingBox:
                    ThreadsView(tab: .needles)
                case .noAds:
                    NoAdsView()
                        .toolbar(.hidden, for: .navigationBar)
                case .needleShop:
                    NeedleShopView()
                case .pins:
                    ThreadsView(tab: .pins)
                }
            }
        }
        .badgeToasts(progress)
        .tint(Theme.yarnDark)
        .sheet(isPresented: $showSettings) {
            SettingsView(onReplayStory: {
                showSettings = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { showPrologue = true }
            })
            .environmentObject(progress)
        }
        .fullScreenCover(isPresented: $showPrologue) {
            PrologueView(onDone: finishPrologue)
        }
        .onOpenURL { url in
            guard let route = DeepLink.route(for: url) else { return }
            Track.deepLink(url.host?.lowercased() ?? "")
            // A first-time player sees the prologue first; the link waits for next time.
            guard progress.data.seenPrologue else { return }
            routes = [route]
        }
        .onReceive(NotificationCenter.default.publisher(for: .purlOpenDaily)) { _ in
            openDailyFromReminder()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { mendStreak() }
        }
        .onAppear {
            mendStreak()
            Store.shared.attach(progress)
            GameCenter.shared.attach(progress)
            #if DEBUG
            BadgeArtExport.runIfAsked()
            #endif
            Reminders.recordVisit()
            if !Ads.screenshotMode {
                ReviewMoments.noteFirstLaunch(levelsSolved: progress.data.levelsSolved)
            }
            // 1.3.1: reminders and Game Center wait for the second session (`PlaySession`).
            // 1.5.3: the ad questions (the tracking prompt, then Google's consent) come on the first launch,
            // once this screen has settled; see `Ads.prepareIfNeeded`.
            // No silent provisional permission any more: the question under the daily card is the one ask.
            let asksAllowed = progress.data.seenPrologue && !PlaySession.isFirst
            Reminders.reschedule(progress)
            openDailyFromReminder()
            if asksAllowed { GameCenter.shared.authenticate() }
            Ads.shared.attach(progress)
            Ads.shared.prepareIfNeeded()
            updateReminderAsk()
            guard !checkedPrologue else { return }
            checkedPrologue = true
            // The prologue now follows level 1. A player who left level 1 for home sees it here.
            if !progress.data.seenPrologue && progress.data.levelsSolved >= 1 && routes.isEmpty { showPrologue = true }
        }
    }

    private func petKitten() {
        guard !kittenAwake else { return }
        Haptics.step()
        withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) { kittenAwake = true }
        progress.petKitten()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            withAnimation(.easeInOut(duration: 0.3)) { kittenAwake = false }
        }
    }

    /// A tapped reminder opens today's patch (not before the prologue).
    private func openDailyFromReminder() {
        guard progress.data.seenPrologue, NotificationRouter.shared.takePendingDaily() else { return }
        routes = [.daily(todayKey)]
    }

    private var topBar: some View {
        HStack {
            TopBarButton(symbol: "gearshape", label: "Settings") { showSettings = true }
            Spacer()
            Text("Purl")
                .font(Theme.title(30))
                .foregroundStyle(Theme.yarnDark)
            Spacer()
            // The daily patch moved to its own card under the title (1.3).
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    /// Today's patch, the streak and when the next one comes (1.3). Replaces the calendar icon.
    /// 1.3.1: the one place Purl asks about reminders, under the daily card the first
    /// time it is seen from the second session on. "Yes" opens the system question.
    private func updateReminderAsk() {
        #if DEBUG
        if Ads.screenshotMode {
            showReminderAsk = UserDefaults.standard.bool(forKey: "reminderAsk")
            return
        }
        #endif
        showReminderAsk = !PlaySession.isFirst && progress.data.seenPrologue
            && !Reminders.wasAsked && !Reminders.isOff
    }

    private var reminderAsk: some View {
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
                    withAnimation { showReminderAsk = false }
                }
            }
            .font(Theme.ui(13, .heavy))
            .foregroundStyle(Theme.sewn)
            Button("No") {
                Track.reminderAnswered(accepted: false)
                Reminders.markAsked()
                withAnimation { showReminderAsk = false }
            }
            .font(Theme.ui(13, .bold))
            .foregroundStyle(Theme.quiet)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var dailyCard: some View {
        let result = progress.result(for: todayKey)
        let streak = progress.streak()
        let tier = PackStore.shared.daily(forKey: todayKey)?.tier.label ?? ""
        // 1.5: once the player has stitched a daily, this week's thread and the tacks
        // sit under the card's first row, and the streak moves down to them.
        let week = showsWeek
        return Button {
            routes.append(.daily(todayKey))
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Group {
                        if result != nil, let design = PatchDesign.forDay(todayKey) {
                            PatchView(design: design)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        } else {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Theme.blush)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(Theme.yarn, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                                )
                                .overlay(Image(systemName: "calendar").foregroundStyle(Theme.yarnDark))
                        }
                    }
                    .frame(width: 46, height: 46)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "Today's patch").kicker)
                            .font(Theme.ui(11, .heavy))
                            .tracking(1.2)
                            .foregroundStyle(Theme.quiet)
                        if let result {
                            Text("Stitched in \(clock(result.seconds))")
                                .font(Theme.ui(16, .heavy))
                                .foregroundStyle(Theme.ink)
                        } else {
                            Text(tier)
                                .font(Theme.ui(16, .heavy))
                                .foregroundStyle(Theme.ink)
                        }
                        HStack(spacing: 4) {
                            if week {
                                if result != nil {
                                    Text("New patch at \(nextDailyTime)")
                                        .foregroundStyle(Theme.quiet)
                                }
                            } else if streak > 0 {
                                Label("\(streak)-day streak", systemImage: "flame.fill")
                                    .foregroundStyle(Theme.yarnDark)
                            } else if result == nil {
                                Text("A new puzzle every day")
                                    .foregroundStyle(Theme.quiet)
                            }
                            if result != nil && !week {
                                if streak > 0 {
                                    Text(verbatim: "·").foregroundStyle(Theme.quiet)
                                }
                                Text("New patch at \(nextDailyTime)")
                                    .foregroundStyle(Theme.quiet)
                            }
                        }
                        .font(Theme.ui(12, .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    }
                    Spacer(minLength: 4)
                    if result != nil {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(Theme.sewn)
                    } else {
                        Text("Play")
                            .font(Theme.ui(14, .heavy))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Theme.yarn, in: Capsule())
                    }
                }
                if week { weekRow(streak: streak) }
            }
            .padding(12)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.grid, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    /// Local time of the next daily patch (midnight UTC).
    private var nextDailyTime: String {
        let calendar = PackStore.dailyCalendar
        let start = calendar.startOfDay(for: Date())
        let next = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        return next.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(AppLocale.current))
    }

    private func clock(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    /// This week's thread, the streak and the tacks held (1.5).
    private func weekRow(streak: Int) -> some View {
        HStack(spacing: 10) {
            WeekThread(marks: WeekThread.marks(daily: progress.data.daily, tacked: progress.data.teyelDays))
            if tacksUsed > 0 {
                Text("A tack held your streak")
                    .font(Theme.ui(12, .heavy))
                    .foregroundStyle(Theme.sageDark)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            } else if streak > 0 {
                Text("\(streak)-day streak")
                    .font(Theme.ui(12, .heavy))
                    .foregroundStyle(Theme.yarnDark)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer(minLength: 4)
            if progress.data.teyels > 0 {
                TackPill(text: TackPill.count(progress.data.teyels))
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Missed days just before today are held by tacks, if there are enough (1.5).
    private func mendStreak() {
        let used = progress.mendStreak()
        guard used > 0 else { return }
        tacksUsed += used
        Track.teyelUsed(used, streak: progress.streak())
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .center) {
                Text(String(localized: "Chapter \(chapter.number)").kicker)
                    .font(Theme.ui(13, .heavy))
                    .tracking(1.4)
                    .foregroundStyle(Theme.quiet)
                Spacer(minLength: 8)
                if progress.data.goldThread >= GoldThread.showFrom {
                    GoldThreadChip(text: String(localized: "Gold thread \(progress.data.goldThread)"), compact: true)
                }
            }
            Text(chapter.title)
                .font(Theme.title(28))
                .foregroundStyle(Theme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
        .padding(.top, 18)
    }

    /// Smaller quilt slots on shorter screens, so the Stitch button stays in view with the daily card.
    static func quiltCell(for height: CGFloat) -> CGFloat {
        if height >= 820 { return 58 }
        if height >= 700 { return 50 }
        if height >= 640 { return 40 }
        return 36
    }

    /// The daily card shows this week's thread once a daily patch has been stitched (1.5).
    private var showsWeek: Bool { !progress.data.daily.isEmpty }

    private func quilt(cell: CGFloat) -> some View {
        QuiltView(chapter: chapter, nextLevel: nextLevel, cell: cell, gap: cell * 0.1,
                  flawless: progress.data.flawless)
            .overlay(alignment: .topTrailing) {
                ArtView.purlPeek(yarn: progress.yarn, needle: progress.equipped(.needle))
                    .frame(width: 74, height: 60)
                    .offset(x: 26, y: -40)
            }
            .overlay(alignment: .bottomLeading) {
                // Düğüm naps on the quilt's corner, wearing the sewing box piece (1.3).
                // A tap wakes him for a moment.
                Button(action: petKitten) {
                    ArtView.kitten(asleep: !kittenAwake, withYarn: true, accessory: progress.equipped(.kitten))
                        .frame(width: cell * 1.35, height: cell * 1.35)
                        .rotationEffect(.degrees(kittenAwake ? -7 : 0), anchor: .bottom)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Düğüm, napping")
                .offset(x: -cell * 0.6, y: cell * 0.38)
            }
            .padding(.top, 16)
    }

    private var progressLine: some View {
        VStack(spacing: 8) {
            HStack {
                Text("\(stitched) of \(Chapter.size) patches")
                Spacer(minLength: 8)
                Text("A memory waits at \(Chapter.size)")
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .font(Theme.ui(14, .bold))
            .foregroundStyle(Theme.quiet)
            ThreadBar(fraction: Double(stitched) / Double(Chapter.size), color: Theme.sage)
        }
        .padding(.horizontal, 40)
        .padding(.top, 14)
    }

    private func finishPrologue() {
        let firstTime = !progress.data.seenPrologue
        progress.markPrologueSeen()
        showPrologue = false
        if firstTime && progress.data.levelsSolved == 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                routes = [.level(progress.data.level)]
            }
        }
    }
}

/// Every chapter quilt so far, and the month quilts of daily patches.
struct AlbumView: View {
    @EnvironmentObject private var progress: ProgressStore
    @Environment(\.dismiss) private var dismiss
    @State private var memory: Chapter? = nil
    @State private var monthImages: [String: Image] = [:]
    /// A missed day picked from a month quilt (1.3).
    @State private var lateDay: String? = nil

    private var todayKey: String { PackStore.dayKey(Date()) }

    var body: some View {
        let current = Chapter(level: progress.data.level)
        ScrollViewReader { reader in
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    TopBarButton(symbol: "chevron.left", label: "Back") { dismiss() }
                    Spacer()
                    Text("Album")
                        .font(Theme.title(26))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }
                .padding(.top, 8)

                sectionTitle("Nine's quilts")
                ForEach(Array((1...current.number).reversed()), id: \.self) { n in
                    chapterRow(Chapter(number: n))
                }

                sectionTitle("Daily quilts")
                    .id("daily")
                Text("Tap a missed day to stitch it. Late patches fill the quilt but not your streak.")
                    .font(Theme.ui(14, .regular))
                    .foregroundStyle(Theme.quiet)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
                ForEach(MonthQuilt.months(with: progress.data.daily)) { month in
                    monthRow(month)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 30)
        }
        .onAppear {
            #if DEBUG
            // CI shots: -albumScroll daily
            if UserDefaults.standard.string(forKey: "albumScroll") == "daily" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { reader.scrollTo("daily", anchor: .top) }
            }
            #endif
        }
        }
        .background(Theme.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(item: $memory) { chapter in
            MemoryView(chapter: chapter, onDone: { memory = nil })
        }
        .navigationDestination(item: $lateDay) { key in
            GameView(session: .daily(key: key))
        }
        .onAppear(perform: renderMonthImages)
    }

    private func sectionTitle(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(Theme.title(22))
            .foregroundStyle(Theme.yarnDark)
            .padding(.top, 26)
    }

    private func chapterRow(_ chapter: Chapter) -> some View {
        let done = max(0, min(Chapter.size, progress.data.level - chapter.firstLevel))
        return VStack(alignment: .leading, spacing: 10) {
            Text(String(localized: "Chapter \(chapter.number) · \(done) of \(Chapter.size)").kicker)
                .font(Theme.ui(12, .heavy))
                .tracking(1.3)
                .foregroundStyle(Theme.quiet)
            HStack(alignment: .firstTextBaseline) {
                Text(chapter.title)
                    .font(Theme.title(20))
                    .foregroundStyle(Theme.ink)
                Spacer()
                if done == Chapter.size && Memories.has(chapter) {
                    Button {
                        memory = chapter
                    } label: {
                        Label("Memory", systemImage: "photo.on.rectangle")
                            .font(Theme.ui(14, .bold))
                            .foregroundStyle(Theme.yarnDark)
                    }
                    .buttonStyle(.plain)
                }
            }
            QuiltView(chapter: chapter, nextLevel: progress.data.level, cell: 40, gap: 4,
                      flawless: progress.data.flawless)
                .frame(maxWidth: .infinity)
        }
        .padding(.top, 18)
    }

    private func monthRow(_ month: MonthQuilt) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(localized: "\(month.stitched(in: progress.data.daily)) of \(month.dayCount()) days").kicker)
                        .font(Theme.ui(12, .heavy))
                        .tracking(1.3)
                        .foregroundStyle(Theme.quiet)
                    Text(month.title())
                        .font(Theme.title(20))
                        .foregroundStyle(Theme.ink)
                }
                Spacer()
                if let image = monthImages[month.id] {
                    ShareLink(item: image, subject: Text("Purl"), message: Text("My \(month.title()) quilt in Purl"),
                              preview: SharePreview("\(month.title()) quilt", image: image)) {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .font(Theme.ui(14, .bold))
                            .foregroundStyle(Theme.yarnDark)
                    }
                }
            }
            MonthQuiltView(month: month, results: progress.data.daily, todayKey: todayKey, cell: 38, gap: 4,
                           thimbles: todayKey.hasPrefix(month.id) ? SewingBox.items(in: .thimble).filter(progress.owns) : [],
                           onOpen: { lateDay = $0 })
                .frame(maxWidth: .infinity)
        }
        .padding(.top, 18)
    }

    @MainActor
    private func renderMonthImages() {
        for month in MonthQuilt.months(with: progress.data.daily) where monthImages[month.id] == nil {
            let renderer = ImageRenderer(content: MonthShareCard(month: month, results: progress.data.daily, todayKey: todayKey))
            renderer.scale = 3
            if let image = renderer.uiImage {
                monthImages[month.id] = Image(uiImage: image)
            }
        }
    }
}

struct SettingsView: View {
    let onReplayStory: () -> Void

    @EnvironmentObject var progress: ProgressStore
    @ObservedObject var store = Store.shared
    @ObservedObject var ads = Ads.shared
    @State var showNoAds = false
    @State var showTrackingInfo = false
    /// The result of "Restore purchase": Settings has no message line, so it shows as an alert.
    @State var restoreMessage: String? = nil
    @State var reminderOn = Reminders.isOn
    @State var showReminderDenied = false
    /// Reminders are on but quiet (Notification Center only), so offer banners.
    @State var remindersQuiet = false
    @Environment(\.dismiss) var dismiss
    @AppStorage(AppSettings.soundKey) var soundOn = true
    @AppStorage(AppSettings.hapticsKey) var hapticsOn = true

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Sound", isOn: $soundOn)
                    Toggle("Haptics", isOn: $hapticsOn)
                    Toggle("Daily patch reminder", isOn: $reminderOn)
                        .onChange(of: reminderOn) { _, on in
                            if on && !Reminders.isOn {
                                Reminders.enable(progress) { granted in
                                    if !granted {
                                        reminderOn = false
                                        showReminderDenied = true
                                    }
                                }
                            } else if !on && Reminders.isOn {
                                Reminders.disable()
                                remindersQuiet = false
                            }
                        }
                    if reminderOn && remindersQuiet {
                        Button("Show reminders as banners") {
                            Reminders.enable(progress) { granted in
                                if granted { remindersQuiet = false }
                            }
                        }
                    }
                } footer: {
                    Text("Purl reminds you around the time you usually play, and goes quiet after a week away.")
                }
                Section {
                    NavigationLink("How to play") {
                        HowToPlayView(showsClose: false)
                    }
                    Button("Watch the story again", action: onReplayStory)
                    Link("Rate Purl on the App Store", destination: AppLinks.writeReview)
                    LabeledContent("Needles in the box", value: "\(progress.data.needles)")
                    LabeledContent("Patches stitched", value: "\(progress.data.levelsSolved)")
                }
                Section("Ads and purchases") {
                    if store.noAds {
                        Label("Ads are off", systemImage: "checkmark.seal.fill")
                    } else {
                        Button(store.removeAdsTitle) { showNoAds = true }
                    }
                    NavigationLink("Buy needles") {
                        NeedleShopView()
                    }
                    Button {
                        Task { restoreMessage = await store.restore().message }
                    } label: {
                        HStack {
                            Text("Restore purchase")
                            if store.busy {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                    .disabled(store.busy)
                    Button("Privacy choices") {
                        ads.openPrivacyChoices { showTrackingInfo = true }
                    }
                }
                Section("Game Center") {
                    Button("Today's leaderboard") { GameCenter.shared.showDailyBoard() }
                    Button("All leaderboards") { GameCenter.shared.showLeaderboards() }
                    Button("Pins") { GameCenter.shared.showAchievements() }
                }
                Section {
                    Link("Privacy policy", destination: AppLinks.privacy)
                    Link("Terms of use", destination: AppLinks.terms)
                    Link("Support", destination: AppLinks.support)
                }
                Section {
                    LabeledContent("Version", value: version)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.paper)
            .sheet(isPresented: $showNoAds) { NoAdsView() }
            .onAppear { Reminders.checkQuiet { remindersQuiet = $0 } }
            .alert("Notifications are off for Purl", isPresented: $showReminderDenied) {
                Button("Open iOS Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("OK", role: .cancel) {}
            } message: {
                Text("Turn on notifications for Purl in iOS Settings to get the daily reminder.")
            }
            .alert("Restore purchase", isPresented: Binding(
                get: { restoreMessage != nil },
                set: { if !$0 { restoreMessage = nil; store.message = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(restoreMessage ?? "")
            }
            .alert("Your privacy choices", isPresented: $showTrackingInfo) {
                Button("Open iOS Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("OK", role: .cancel) {}
            } message: {
                Text("No consent form is needed where you are. To stop ads from using your advertising identifier, turn off Allow Tracking for Purl in iOS Settings, or in Privacy & Security › Tracking. Ads still show, just less personal.")
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(Theme.yarnDark)
    }
}

struct HowToPlayView: View {
    var showsClose = true
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("How to play")
                    .font(Theme.title(28))
                    .foregroundStyle(Theme.ink)
                Spacer()
                if showsClose {
                    TopBarButton(symbol: "xmark", label: "Close") { dismiss() }
                }
            }
            rule("1", "Start on button 1 and drag. Purl is the yarn.")
            rule("2", "Sew the buttons in order: 1, 2, 3…")
            rule("3", "Pass through every hole once and finish on the last button.")
            rule("—", "Dashed seams can't be crossed. Drag back over the yarn to undo.")
            rule("!", "If Purl runs out of holes, the yarn tangles and a spool is lost. Finish with all 3 for a gold stitch.")
            rule("✦", "Each finished level becomes a patch in Nine's quilt.")
            Spacer()
        }
        .padding(24)
        .background(Theme.paper.ignoresSafeArea())
        .presentationDetents([.medium, .large])
    }

    private func rule(_ mark: String, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(mark)
                .font(Theme.ui(13, .heavy))
                .foregroundStyle(Theme.buttonText)
                .frame(width: 26, height: 26)
                .background(Theme.button, in: Circle())
            Text(text)
                .font(Theme.ui(16, .regular))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Stitched under the home quilt once all 28 sewing box pieces are collected (1.2).
struct NineSignature: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: "Nine")
                .font(.custom("SnellRoundhand-Bold", size: 22))
                .foregroundStyle(Theme.sewn)
            Capsule()
                .stroke(Theme.sewn, style: StrokeStyle(lineWidth: 1.6, dash: [4, 3]))
                .frame(width: 52, height: 2)
        }
        .rotationEffect(.degrees(-6))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Nine's signature"))
    }
}

import SwiftUI
import StoreKit

enum Session: Hashable {
    case daily(key: String)
    case levels
}

/// States CI opens straight into for screenshots.
enum DebugScene: String, Hashable {
    case tangle, spools, needleBox, patch, chapter, memory, midway, reward, knock
    /// 1.5 CI shots: a tangle that cuts the gold thread, the gold thread intro.
    case threadTangle, goldIntro
    /// 1.5.1 CI shot: the one-time needle card.
    case needleTip
}

struct GameView: View {
    let session: Session
    let debugScene: DebugScene?

    @EnvironmentObject private var progress: ProgressStore
    @ObservedObject private var ads = Ads.shared
    @ObservedObject private var store = Store.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var levelNumber: Int
    @State private var board: PathBoard
    @State private var spools = GameView.spoolsPerLevel
    @State private var startedAt = Date()
    @State private var finalSeconds: Int? = nil
    @State private var hintsUsed = 0
    @State private var reveal: Double = 0
    @State private var hintCells: Set<Int> = []
    @State private var flashCell: Int? = nil
    @State private var bumpedThimble: Int? = nil
    @State private var tracking = false
    @State private var mood: PurlMood = .normal
    @State private var kittenVisible = false
    @State private var showNeedleBox = false
    @State private var showPatch = false
    /// Most levels end with a small panel under the stitched board instead of the full card (1.3).
    @State private var showCompactPatch = false
    @State private var showTangleTip = false
    /// 1.5 gold thread: what the finish did to it, the one-time intro, and the tangle
    /// card's gold line with its once-per-level spool restore.
    @State private var goldStep: GoldThreadStep? = nil
    /// The buttons under "Patch stitched" (1.5.1).
    @State private var patchTokens: [PatchToken] = []
    /// A spool just lost or brought back: the top bar shows "−1" / "+1" over it.
    @State private var spoolFx: SpoolFx? = nil
    @State private var showGoldIntro = false
    @State private var threadCut = false
    @State private var restoredSpool = false
    @State private var showHardIntro = false
    @State private var showNeedleTip = false
    @State private var showNoAds = false
    /// 1.3: level 5's panel asked about reminders. 1.3.1 moved that ask to the home
    /// daily card, so this stays false outside old CI scenes.
    @State private var askReminder = false
    /// Needles that just arrived, shown as a burst over the board (1.3.1).
    @State private var reward: NeedleReward? = nil
    /// The prologue, shown once after level 1 (1.3.1).
    @State private var showPrologue = false
    /// Finished drags and cuts on this board, for analytics.
    @State private var moves = 0
    /// The needle box card opened by itself the first time the needles ran out (1.4).
    @State private var needleOffer = false
    static let needleOfferKey = "needleOfferShown"
    @Environment(\.requestReview) private var requestReview
    @State private var showChapter = false
    @State private var showMemory = false
    @State private var prepared = false
    @State private var tangles = 0
    /// Holes taken back with Undo on this board, and whether it tangled one hole short (secret pins).
    @State private var undoneHoles = 0
    @State private var tangledAtLastHole = false
    /// Düğüm opens his eyes for a moment when tapped.
    @State private var kittenAwake = false
    /// Earlier lines, newest last, so Undo takes back a whole move: a drag, a cut,
    /// a needle hint or a restart. Cleared when a level (re)starts from scratch.
    @State private var history: [[Int]] = []
    /// The line when the current touch began.
    @State private var touchStartLine: [Int]? = nil
    /// A touch that lands on the line (not on its end) cuts it only once the finger
    /// moves on to another hole, so a brushed finger never wipes the line.
    @State private var pendingCut: Int? = nil

    /// Spools are a score, not lives: a tangle costs one, and a level finished with all
    /// three gets a gold stitch in the quilt. Running out never stops play (1.2.2).
    static let spoolsPerLevel = 3
    private let revealDuration = 1.6
    /// The daily day when this screen opened, so a puzzle finished after midnight UTC still counts.
    @State private var openedDay = PackStore.dayKey(Date())

    init(session: Session, startLevel: Int = 1, debugScene: DebugScene? = nil) {
        self.session = session
        self.debugScene = debugScene
        let puzzle: Puzzle
        switch session {
        case .daily(let key):
            puzzle = PackStore.shared.daily(forKey: key) ?? PackStore.shared.daily(for: Date()) ?? PackStore.shared.levels[0]
        case .levels:
            puzzle = PackStore.shared.level(startLevel) ?? PackStore.shared.levels[0]
        }
        _levelNumber = State(initialValue: max(1, startLevel))
        _board = State(initialValue: PathBoard(puzzle: puzzle))
    }

    private var puzzle: Puzzle { board.puzzle }
    private var solved: Bool { finalSeconds != nil }
    private var isDaily: Bool {
        if case .daily = session { return true }
        return false
    }
    private var chapter: Chapter { Chapter(level: levelNumber) }
    /// A missed day opened from the album: no streak, no leaderboard.
    private var isLateDaily: Bool {
        if case .daily(let key) = session { return key < openedDay }
        return false
    }
    /// No spool lost on this level.
    private var flawless: Bool { !isDaily && spools == GameView.spoolsPerLevel }
    /// 1.5.1: how this level is being finished. Help (a needle, a restored spool) costs the gold stitch.
    private var grade: SolveGrade {
        SolveGrade(spoolsLeft: spools, spoolsPerLevel: GameView.spoolsPerLevel, isBoss: !isDaily && puzzle.kind.isBoss,
                   needlesUsed: hintsUsed, restoredSpool: restoredSpool)
    }
    /// A gold stitch is still possible here and a needle would cost it.
    private var needleCostsGold: Bool { !isDaily && grade.goldStitch }
    private var locked: Bool {
        solved || mood == .tangled || showNeedleBox || showPatch || showChapter || showMemory || showHardIntro
    }

    /// The gold thread is on the line in this level (1.5): a first solve from level 10 with
    /// the thread on show. A hard patch keeps the thread whatever the spools, so it is not.
    private var threadAtStake: Bool {
        !isDaily && !puzzle.kind.isBoss && levelNumber >= GoldThread.startLevel
            && levelNumber >= progress.data.level && progress.data.goldThread >= GoldThread.showFrom
    }

    private var threadChipText: String {
        let length = progress.data.goldThread
        if spools < GameView.spoolsPerLevel { return String(localized: "Gold thread snapped at \(length)") }
        if grade.assisted {
            return "\(String(localized: "Gold thread \(length)")) · \(String(localized: "on hold"))"
        }
        return "\(String(localized: "Gold thread \(length)")) · \(String(localized: "keep your spools"))"
    }

    private var design: PatchDesign {
        switch session {
        case .daily(let key):
            return PatchDesign.forDaily(puzzle, key: key)
        case .levels:
            return PatchDesign.forLevel(levelNumber) ?? PatchDesign(puzzle: puzzle, palette: chapter.palette)
        }
    }

    /// Teaching levels (1.4): the hand traces the line through the first piece, and the
    /// pieces breathe, until the yarn gets there. No words.
    private var pieceGuide: [Int] {
        guard !isDaily, puzzle.kind == .teach, !solved, let i = firstPieceIndex, board.path.count <= i else { return [] }
        let lo = max(0, i - 2)
        let hi = min(puzzle.solution.count - 1, i + 2)
        return Array(puzzle.solution[lo...hi])
    }

    private var piecePulse: [Int] {
        guard !isDaily, puzzle.kind == .teach, !solved else { return [] }
        let cells = puzzle.thimbles.union(puzzle.straights).union(puzzle.ribbons.keys).union(puzzle.tunnels.keys)
        return cells.filter { !board.contains($0) }.sorted()
    }

    /// Where the solution first meets a piece (for a thimble: first passes beside it).
    private var firstPieceIndex: Int? {
        puzzle.solution.firstIndex { cell in
            if puzzle.ribbons[cell] != nil || puzzle.straights.contains(cell) || puzzle.tunnels[cell] != nil { return true }
            return puzzle.neighbours(of: cell).contains { puzzle.thimbles.contains($0) }
        }
    }

    /// Levels 1–3 show a hand tracing the first run.
    private var guide: [Int] {
        guard !isDaily, levelNumber <= 3, !solved else { return [] }
        return PatchDesign.tutorialGuide(for: puzzle)
    }

    private var title: String {
        if isDaily { return isLateDaily ? String(localized: "Daily patch") : String(localized: "Today's patch") }
        return String(localized: "Level \(levelNumber)")
    }

    private var ribbonTitle: String {
        if case .daily(let key) = session {
            return "\(PackStore.displayDay(key)) · \(puzzle.tier.label)".kicker
        }
        return String(localized: "\(chapter.title) · Patch \(Chapter.slot(of: levelNumber) + 1) of \(Chapter.size)").kicker
    }

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                ribbon
                Spacer(minLength: 12)
                boardArea
                Spacer(minLength: 12)
                if showCompactPatch {
                    compactPatch
                } else {
                    controls
                }
            }

            if showNeedleBox {
                dimmer.onTapGesture { withAnimation { showNeedleBox = false } }
                OverlayCard {
                    needleBox
                }
                .transition(.move(edge: .bottom))
            }
            if showPatch {
                PatchCompleteView(session: session, level: levelNumber, design: design,
                                  seconds: finalSeconds ?? 0, hints: hintsUsed, flawless: grade.goldStitch, late: isLateDaily,
                                  tokens: patchTokens,
                                  onNext: next, onDone: { dismiss() },
                                  onReplayTune: replayTune)
                    .transition(.move(edge: .bottom))
            }
            if showMemory {
                MemoryView(chapter: chapter, onDone: {
                    withAnimation(.easeInOut(duration: 0.35)) {
                        showMemory = false
                        showChapter = true
                    }
                })
                .transition(.opacity)
            }
            if showChapter {
                ChapterCompleteView(chapter: chapter, onContinue: { load(level: chapter.lastLevel + 1) })
                    .transition(.opacity)
            }
            if showHardIntro {
                dimmer
                OverlayCard {
                    HardIntroSheet(bonusNeedles: puzzle.kind.bonusNeedles) {
                        startedAt = Date()
                        withAnimation(.easeInOut(duration: 0.25)) { showHardIntro = false }
                    }
                }
                .transition(.move(edge: .bottom))
            }
            if let reward {
                NeedleRewardBurst(reward: reward) {
                    if self.reward == reward { self.reward = nil }
                }
                .id(reward.id)
                .transition(.opacity)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showNoAds) { NoAdsView(source: "patch") }
        .fullScreenCover(isPresented: $showPrologue) {
            PrologueView(onDone: {
                progress.markPrologueSeen()
                showPrologue = false
                load(level: levelNumber + 1)
            })
        }
        .onAppear {
            ads.gameOnScreen = true
            prepare()
        }
        .onDisappear { ads.gameOnScreen = false }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { saveRun() }
        }
    }

    // MARK: - Layout

    private var topBar: some View {
        HStack {
            TopBarButton(symbol: "house", label: "Home") {
                saveRun()
                dismiss()
            }
            .frame(width: 84, alignment: .leading)
            Spacer()
            Text(title)
                .font(Theme.ui(20, .heavy))
                .foregroundStyle(Theme.ink)
            Spacer()
            Group {
                if isDaily {
                    TimelineView(.periodic(from: startedAt, by: 1)) { context in
                        Text(clock(finalSeconds ?? Int(context.date.timeIntervalSince(startedAt))))
                            .font(Theme.ui(18, .heavy).monospacedDigit())
                            .foregroundStyle(Theme.ink)
                    }
                } else {
                    HStack(spacing: 2) {
                        ForEach(0..<GameView.spoolsPerLevel, id: \.self) { i in
                            SpoolIcon(full: i < spools, yarn: progress.yarn)
                                .scaleEffect(spoolScale(i))
                                .rotationEffect(.degrees(spoolTilt(i)))
                                .overlay(alignment: .bottom) {
                                    if let fx = spoolFx, fx.index == i {
                                        SpoolDelta(gained: fx.gained)
                                            .id(fx.id)
                                    }
                                }
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(spools) of \(GameView.spoolsPerLevel) spools left")
                }
            }
            .frame(width: 84, alignment: .trailing)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private func spoolScale(_ index: Int) -> CGFloat {
        guard let fx = spoolFx, fx.index == index, fx.pulse else { return 1 }
        return 1.35
    }

    private func spoolTilt(_ index: Int) -> Double {
        guard let fx = spoolFx, fx.index == index, fx.pulse, !fx.gained else { return 0 }
        return -18
    }

    private var ribbon: some View {
        VStack(spacing: 10) {
            Text(ribbonTitle)
                .font(Theme.ui(13, .heavy))
                .tracking(1.4)
                .foregroundStyle(Theme.quiet)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if !isDaily && puzzle.kind.isBoss {
                bossBadge
            } else if threadAtStake && !solved {
                GoldThreadChip(text: threadChipText, snapped: spools < GameView.spoolsPerLevel)
                    .transition(.opacity)
            }
            HStack(spacing: 10) {
                ThreadBar(fraction: board.filledFraction, color: Theme.yarn)
                Text("\(board.path.count) / \(puzzle.openCount)")
                    .font(Theme.ui(14, .heavy).monospacedDigit())
                    .foregroundStyle(Theme.quiet)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(board.path.count) of \(puzzle.openCount) holes stitched")
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
    }

    /// Every 10th level is a hard patch, every 30th a very hard one (1.4): it says what it pays.
    private var bossBadge: some View {
        HStack(spacing: 6) {
            Image(systemName: puzzle.kind == .veryhard ? "star.circle.fill" : "star.fill")
                .foregroundStyle(Theme.buttonDark)
            Text(puzzle.kind == .veryhard ? "Very hard patch" : "Hard patch")
                .font(Theme.ui(13, .heavy))
                .foregroundStyle(Theme.ink)
            Text(verbatim: "·").foregroundStyle(Theme.quiet)
            NeedleIcon(size: 16)
                .opacity(grade.assisted ? 0.45 : 1)
            // 1.5.1: after a needle the reward is gone, and the badge shows it.
            Text(verbatim: "+\(puzzle.kind.bonusNeedles)")
                .font(Theme.ui(13, .heavy))
                .strikethrough(grade.assisted)
                .foregroundStyle(grade.assisted ? Theme.quiet : Theme.ink)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(Theme.button.opacity(0.22), in: Capsule())
        .overlay(Capsule().stroke(Theme.button, lineWidth: 1.5))
    }

    private var boardArea: some View {
        BoardView(puzzle: puzzle, path: board.path, reveal: reveal, design: design, hintCells: hintCells,
                  flashCell: flashCell, mood: mood, yarn: progress.yarn,
                  needle: progress.equipped(.needle), buttons: progress.equipped(.buttons), guide: guide,
                  pieceGuide: pieceGuide, piecePulse: piecePulse,
                  onTouch: { cell, first in touch(cell, first: first) },
                  onRelease: release)
            .padding(.horizontal, 20)
            .overlay(alignment: .topTrailing) {
                // Düğüm steps aside while the tangle card shows: its corner holds the OK, and small phones need the room.
                if kittenVisible && !showTangleTip {
                    ArtView.kittenPeek(accessory: progress.equipped(.kitten))
                        .frame(width: 96, height: 74)
                        .offset(x: -24, y: -60)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .top) {
                if showTangleTip {
                    tangleTip
                        .padding(.horizontal, 28)
                        .offset(y: -8)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                } else if showNeedleTip {
                    NeedleTipCard(thread: threadAtStake ? progress.data.goldThread : 0) {
                        withAnimation(.easeOut(duration: 0.2)) { showNeedleTip = false }
                    }
                    .padding(.horizontal, 28)
                    .offset(y: -8)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                } else if showGoldIntro {
                    GoldThreadIntro { withAnimation(.easeOut(duration: 0.2)) { showGoldIntro = false } }
                        .padding(.horizontal, 28)
                        .offset(y: -8)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
    }

    /// Once, at the first tangle: what happened and why spools matter. When it cut the
    /// gold thread, it says so and offers the spool back once (1.5).
    private var tangleTip: some View {
        NoticeCard(tone: .loss, title: "Purl got tangled",
                   message: "No holes were left to go. The yarn winds back to the last button and Düğüm takes a spool. Keep all 3 for a gold stitch.",
                   showsOK: !threadCut,
                   onOK: { withAnimation(.easeOut(duration: 0.2)) { showTangleTip = false } }) {
            SpoolLostArt()
        } extra: {
            if threadCut {
                Label {
                    Text("Gold thread snapped at \(progress.data.goldThread)")
                } icon: {
                    Image(systemName: "scissors").foregroundStyle(Theme.buttonDark)
                }
                .font(Theme.ui(13, .heavy))
                .foregroundStyle(Theme.goldText)
                .padding(.top, 2)
                HStack(spacing: 14) {
                    if RemoteValues.current.spoolRestoreAd && !restoredSpool {
                        restoreButton
                    }
                    Button("OK") { withAnimation(.easeOut(duration: 0.2)) { showTangleTip = false } }
                        .font(Theme.ui(14, .heavy))
                        .foregroundStyle(Theme.sewn)
                }
                .padding(.top, 4)
            }
        }
    }

    /// Brings the lost spool back once per level, so the gold thread holds (1.5).
    /// A rewarded ad; free for No Ads owners, like their needle boxes.
    private var restoreButton: some View {
        Button(action: restoreSpool) {
            Label {
                if store.noAds {
                    Text("Get the spool back")
                } else if adReady {
                    Text("Restore with ad")
                } else {
                    Text("Looking for an ad…")
                }
            } icon: {
                Image(systemName: store.noAds ? "arrow.uturn.backward" : "play.fill")
                    .font(.system(size: 11, weight: .heavy))
            }
            .font(Theme.ui(13, .heavy))
            .foregroundStyle(.white)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 14)
            .frame(height: 36)
            .background(
                Capsule()
                    .fill(Theme.yarn)
                    .shadow(color: Theme.yarnDark, radius: 0, y: 2)
            )
            .overlay(alignment: .topTrailing) {
                // What it brings back: one spool.
                SpoolIcon(full: true, size: 18, yarn: progress.yarn)
                    .background(Circle().fill(Theme.card).frame(width: 20, height: 20))
                    .offset(x: 6, y: -8)
            }
        }
        .buttonStyle(.plain)
        .opacity(store.noAds || adReady ? 1 : 0.55)
        .disabled(!store.noAds && !adReady)
    }

    private var controls: some View {
        HStack(spacing: 28) {
            RoundControl(label: "Undo", action: undo) {
                Image(systemName: "arrow.uturn.backward").font(.system(size: 22, weight: .semibold))
            }
            .disabled(locked || (board.path.count <= 1 && history.isEmpty))
            RoundControl(label: "Needle hint, \(progress.data.needles) left",
                         badge: progress.data.needles > 0 ? "\(progress.data.needles)" : "+",
                         action: hint) {
                NeedleIcon()
            }
            .disabled(locked)
            RoundControl(label: "Restart", action: restart) {
                Image(systemName: "arrow.counterclockwise").font(.system(size: 22, weight: .semibold))
            }
            .disabled(locked || board.path.count <= 1)
        }
        .frame(maxWidth: .infinity)
        .overlay(alignment: .trailing) {
            // Düğüm naps beside the buttons, wearing the sewing box piece, and wakes at a tangle.
            if !kittenVisible {
                Button(action: petKitten) {
                    ArtView.kitten(asleep: !kittenAwake, withYarn: false, accessory: progress.equipped(.kitten))
                        .frame(width: 56, height: 56)
                        .rotationEffect(.degrees(kittenAwake ? -7 : 0), anchor: .bottom)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Düğüm, napping")
                .padding(.trailing, 6)
                .offset(y: 6)
                .transition(.opacity)
            }
        }
        .padding(.bottom, 28)
    }

    /// The end of most levels: the stitched board stays in view with a small panel under it.
    private var compactPatch: some View {
        VStack(spacing: 10) {
            Text("Patch stitched")
                .font(Theme.title(26))
                .foregroundStyle(Theme.ink)
            if !isDaily && !patchTokens.isEmpty {
                PatchRewardsRow(tokens: patchTokens)
            }
            HStack(spacing: 12) {
                PatchShareButton(design: design,
                                 kicker: String(localized: "Level \(levelNumber) · Patch \(Chapter.slot(of: levelNumber) + 1) of \(Chapter.size)").kicker,
                                 line: chapter.title, text: compactShareText)
                RoundControl(label: "Play this patch's tune", action: replayTune) {
                    Image(systemName: "music.note").font(.system(size: 20, weight: .semibold))
                }
                Button("Next level", action: next)
                    .buttonStyle(PrimaryButtonStyle())
            }
            if askReminder {
                reminderAsk
            } else if levelNumber >= AdPolicy.firstInterstitialLevel && !store.noAds {
                Button("Remove ads") { showNoAds = true }
                    .font(Theme.ui(13, .bold))
                    .foregroundStyle(Theme.quiet)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 20)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    /// The soft question before iOS asks, the same one the first daily patch asks.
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
                    withAnimation { askReminder = false }
                }
            }
            .font(Theme.ui(13, .heavy))
            .foregroundStyle(Theme.sewn)
            Button("No") {
                Track.reminderAnswered(accepted: false)
                Reminders.markAsked()
                withAnimation { askReminder = false }
            }
            .font(Theme.ui(13, .bold))
            .foregroundStyle(Theme.quiet)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var compactShareText: String {
        let tagline = String(localized: "One thread. Every hole. Buttons in order.")
        return "\(String(localized: "Purl · Level \(levelNumber)")) · \(chapter.title)\n\(tagline)\n\(AppLinks.appStore.absoluteString)"
    }

    private var dimmer: some View {
        Color.black.opacity(0.38).ignoresSafeArea().transition(.opacity)
    }

    private var needleBox: some View {
        VStack(spacing: 14) {
            NeedleIcon(size: 44)
            Text("The needle box is empty")
                .font(Theme.title(26))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text("A needle stitches the next three holes for you. Purl can open a fresh box.")
                .font(Theme.ui(16, .regular))
                .foregroundStyle(Theme.quiet)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            let freeLeft = progress.freeBoxesLeft()
            // No Ads owners open the box without an ad, a few times a day. So does a new
            // player in the first session, where Purl asks nothing (no ad questions yet).
            if (store.noAds || PlaySession.isFirst) && freeLeft > 0 {
                Button {
                    if progress.openFreeBox() {
                        Track.freeNeedleBox(left: freeLeft - 1)
                        celebrate(ProgressData.needlesPerBox)
                    }
                    withAnimation(.easeInOut(duration: 0.25)) { showNeedleBox = false }
                } label: {
                    Label("2 needles · free", systemImage: "gift")
                }
                .buttonStyle(PrimaryButtonStyle(height: 60))
                Text("Free boxes today: \(freeLeft) of \(ProgressData.freeBoxesPerDay)")
                    .font(Theme.ui(13, .bold))
                    .foregroundStyle(Theme.quiet)
            } else {
                Button {
                    watchAd(reward: "needles") {
                        progress.addNeedles(ProgressData.needlesPerBox)
                        withAnimation(.easeInOut(duration: 0.25)) { showNeedleBox = false }
                        celebrate(ProgressData.needlesPerBox)
                    }
                } label: {
                    if adReady {
                        Label("2 needles · watch an ad", systemImage: "play.fill")
                    } else {
                        Label("Looking for an ad…", systemImage: "play.fill")
                    }
                }
                .buttonStyle(PrimaryButtonStyle(height: 60))
                .disabled(!adReady)
                if store.noAds {
                    Text("Free boxes are back tomorrow.")
                        .font(Theme.ui(13, .bold))
                        .foregroundStyle(Theme.quiet)
                }
            }
            NeedlePacksRow(onBought: { added in
                withAnimation(.easeInOut(duration: 0.25)) { showNeedleBox = false }
                celebrate(added)
            })
            .padding(.top, 4)
            // The one-time offer when needles first run out (1.4) also names No Ads.
            if needleOffer && !store.noAds {
                Button("Remove ads") {
                    withAnimation(.easeInOut(duration: 0.25)) { showNeedleBox = false }
                    showNoAds = true
                }
                .font(Theme.ui(15, .heavy))
                .foregroundStyle(Theme.sewn)
            }
            Button("Not now") {
                withAnimation(.easeInOut(duration: 0.25)) { showNeedleBox = false }
            }
            .buttonStyle(SecondaryButtonStyle())
        }
    }

    // MARK: - Ads

    /// A rewarded ad is ready (or ads are not configured, so the reward is free).
    private var adReady: Bool {
        ads.rewardedReady || !ads.configured || Ads.screenshotMode
    }

    /// Needles in the box: the reward card, a beat after the box card slides away. It names
    /// where the needles came from (1.5.1) and counts the box up to its new total.
    private func celebrate(_ amount: Int, parts: [NeedleReward.Part] = []) {
        guard amount > 0 else { return }
        // CI: `-skipBurst YES` keeps the card off, so the patch buttons under it show.
        if Ads.screenshotMode && UserDefaults.standard.bool(forKey: "skipBurst") { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            withAnimation(.easeOut(duration: 0.2)) {
                reward = NeedleReward(amount: amount, total: progress.data.needles, parts: parts)
            }
        }
    }

    private func watchAd(reward kind: String, _ reward: @escaping () -> Void) {
        guard ads.configured, !Ads.screenshotMode else {
            Track.rewardedAd(reward: kind, result: "free")
            reward()
            return
        }
        ads.showRewarded { result in
            Track.rewardedAd(reward: kind, result: result.rawValue)
            if result == .earned { reward() }
        }
    }

    // MARK: - Setup

    private func prepare() {
        guard !prepared else { return }
        prepared = true
        ads.prepareIfNeeded()
        if !isDaily { ads.levelOpened(levelNumber, noAds: store.noAds) }
        switch session {
        case .levels:
            Track.levelStarted(levelNumber, tier: puzzle.tier.rawValue, kind: puzzle.kindLabel)
            if let run = progress.savedRun(for: levelNumber) {
                board.restore(run.path)
                spools = min(GameView.spoolsPerLevel, max(0, run.spools))
            }
            if debugScene == nil { offerHardIntro() }
        case .daily(let key):
            if let result = progress.result(for: key) {
                // Already stitched today: show the patch again.
                board.applyHint(steps: puzzle.cellCount)
                finalSeconds = result.seconds
                hintsUsed = result.hints
                reveal = 1
                mood = .happy
                showPatch = true
            }
        }
        if let debugScene { applyDebug(debugScene) }
    }

    /// The pack's first hard patch. Players already past it never see the card.
    static let firstHardLevel: Int = (PackStore.shared.levels.firstIndex { $0.kind.isBoss } ?? 49) + 1

    /// Once, before the first hard patch (1.5).
    private func offerHardIntro() {
        guard !isDaily, puzzle.kind.isBoss, levelNumber >= progress.data.level, !progress.data.seenHardIntro,
              levelNumber == GameView.firstHardLevel else { return }
        progress.markHardIntroSeen()
        Track.hardIntroShown(level: levelNumber)
        withAnimation(.easeInOut(duration: 0.3).delay(0.2)) { showHardIntro = true }
    }

    private func applyDebug(_ scene: DebugScene) {
        switch scene {
        case .tangle:
            if let demo = PathBoard.demoTangle(for: puzzle) { board = demo }
            spools = 2
            mood = .tangled
            kittenVisible = true
            showTangleTip = !progress.data.seenTangleTip
        case .spools:
            // Out of spools: play goes on, the patch just won't get its gold stitch.
            if let demo = PathBoard.demoTangle(for: puzzle) {
                board = demo
                board.rewindToLastButton()
            }
            spools = 0
        case .needleBox:
            // CI: `-needleOffer YES` shows the one-time first-empty offer (1.4).
            needleOffer = UserDefaults.standard.bool(forKey: "needleOffer")
            showNeedleBox = true
        case .patch:
            board.applyHint(steps: puzzle.cellCount)
            startedAt = Date().addingTimeInterval(-94)
            if let raw = UserDefaults.standard.string(forKey: "spoolsLeft"), let left = Int(raw) {
                spools = min(GameView.spoolsPerLevel, max(0, left))
            }
            // 1.5.1 CI: `-needlesUsed N` finishes the patch as if N needles were used.
            hintsUsed = max(0, UserDefaults.standard.integer(forKey: "needlesUsed"))
            finish()
        case .midway:
            // CI: `-midwayPercent N` sews N% of the line (default 55).
            let percent = UserDefaults.standard.integer(forKey: "midwayPercent")
            board.applyHint(steps: puzzle.solution.count * (percent > 0 ? min(percent, 95) : 55) / 100)
        case .knock:
            // The yarn has just knocked into a thimble: sew up to the first hole beside one.
            if let i = puzzle.solution.firstIndex(where: { cell in puzzle.thimbles.contains { puzzle.adjacent($0, cell) } }) {
                board.applyHint(steps: i)
            }
            flashCell = puzzle.thimbles.first { puzzle.adjacent($0, board.head) } ?? puzzle.thimbles.min()
        case .chapter:
            board.applyHint(steps: puzzle.cellCount)
            finalSeconds = 60
            reveal = 1
            mood = .happy
            showChapter = true
        case .memory:
            board.applyHint(steps: puzzle.cellCount)
            finalSeconds = 60
            reveal = 1
            mood = .happy
            showMemory = true
        case .reward:
            board.applyHint(steps: puzzle.solution.count * 9 / 20)
            reward = NeedleReward(amount: ProgressData.needlesPerBox,
                                  total: progress.data.needles + ProgressData.needlesPerBox)
        case .threadTangle:
            // CI: the seeded gold thread (`-goldThread N`) is cut by a tangle; the card offers the spool back.
            if let demo = PathBoard.demoTangle(for: puzzle) { board = demo }
            spools = 2
            mood = .tangled
            kittenVisible = true
            threadCut = true
            showTangleTip = true
        case .needleTip:
            // CI: the first needle on a level with the gold thread on show.
            board.applyHint(steps: 3)
            hintsUsed = 1
            showNeedleTip = true
        case .goldIntro:
            board.applyHint(steps: puzzle.cellCount)
            finalSeconds = 70
            reveal = 1
            mood = .happy
            goldStep = GoldThreadStep(before: 1, after: 2, needles: 0)
            showCompactPatch = true
            showGoldIntro = true
        }
    }

    // MARK: - Input

    private func touch(_ cell: Int, first: Bool) {
        guard !locked else { return }
        if first && showTangleTip {
            withAnimation(.easeOut(duration: 0.2)) { showTangleTip = false }
        }
        if first && showNeedleTip {
            withAnimation(.easeOut(duration: 0.2)) { showNeedleTip = false }
        }
        if first {
            touchStartLine = board.path
            pendingCut = nil
            if board.contains(cell) && cell != board.head {
                // Landing on the line does nothing yet; moving on from here cuts it.
                tracking = true
                pendingCut = cell
                return
            }
            // Otherwise a touch starts at the head or right next to it.
            if cell == board.head || puzzle.canStep(from: board.head, to: cell) {
                tracking = true
            } else {
                tracking = false
                return
            }
        }
        guard tracking else { return }
        if let cut = pendingCut {
            guard cell != cut else { return }
            pendingCut = nil
            board.move(to: cut)
        }
        follow(to: cell)
    }

    private func release() {
        tracking = false
        pendingCut = nil
        bumpedThimble = nil
        if let start = touchStartLine, start != board.path {
            remember(start)
            moves += 1
        }
        touchStartLine = nil
        saveRun()
    }

    /// Keeps a line Undo can return to (the last 60 moves).
    private func remember(_ line: [Int]) {
        guard history.last != line else { return }
        history.append(line)
        if history.count > 60 { history.removeFirst(history.count - 60) }
    }

    /// Walks the head toward the finger one cell at a time, so fast drags don't skip cells.
    private func follow(to target: Int) {
        var guardSteps = 0
        while board.head != target && guardSteps < 16 && !locked {
            guardSteps += 1
            let next: Int
            if board.contains(target) {
                next = target
            } else {
                let hr = puzzle.row(of: board.head)
                let hc = puzzle.col(of: board.head)
                let dr = puzzle.row(of: target) - hr
                let dc = puzzle.col(of: target) - hc
                let vertical = puzzle.cell(row: hr + (dr > 0 ? 1 : -1), col: hc)
                let horizontal = puzzle.cell(row: hr, col: hc + (dc > 0 ? 1 : -1))
                if abs(dr) >= abs(dc), dr != 0 {
                    next = (puzzle.canStep(from: board.head, to: vertical) || dc == 0) ? vertical : horizontal
                } else if dc != 0 {
                    next = (puzzle.canStep(from: board.head, to: horizontal) || dr == 0) ? horizontal : vertical
                } else {
                    break
                }
            }
            let step = board.move(to: next)
            if step == .ignored && puzzle.thimbles.contains(next) && puzzle.adjacent(board.head, next) {
                bumpThimble(next)
                break
            }
            // Through a needle hole: the yarn came out somewhere else. The finger is
            // still on the first hole, so this drag ends; the next touch starts at Purl.
            let jumped = step != .retracted && board.head != next
            if !react(to: step, cell: next) { break }
            if jumped {
                tracking = false
                Haptics.number()
                break
            }
        }
    }

    /// Returns true when the head moved and following may continue.
    private func react(to step: PathBoard.Step, cell: Int) -> Bool {
        switch step {
        case .extended:
            hintCells.remove(cell)
            Haptics.step()
            Sound.shared.stitch(progress: board.filledFraction)
            return checkTangle()
        case .reachedNumber(let k):
            hintCells.remove(cell)
            Haptics.number()
            let notes = PatchDesign.melody(for: puzzle)
            if k - 1 >= 0 && k - 1 < notes.count { Sound.shared.button(note: notes[k - 1]) }
            return checkTangle()
        case .retracted:
            return true
        case .solved:
            finish()
            return false
        case .blocked:
            Haptics.blocked()
            Sound.shared.blocked()
            flash(cell)
            return false
        case .ignored:
            return false
        }
    }

    private func checkTangle() -> Bool {
        guard board.isTangled else { return true }
        tangle()
        return false
    }

    /// The yarn tried to go into a thimble: a soft knock and a blush on the thimble,
    /// once per push, so the rule teaches itself without words.
    private func bumpThimble(_ cell: Int) {
        guard bumpedThimble != cell else { return }
        bumpedThimble = cell
        Haptics.blocked()
        Sound.shared.blocked()
        flash(cell)
        Track.thimbleBump(level: isDaily ? nil : levelNumber)
    }

    private func flash(_ cell: Int) {
        guard puzzle.numbers[cell] != nil || puzzle.thimbles.contains(cell) else { return }
        flashCell = cell
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            if flashCell == cell { flashCell = nil }
        }
    }

    /// Dead end: Düğüm paws at the yarn, a spool goes, and the yarn winds back
    /// to the last button. Play goes on with no spools left. The daily patch has no spools.
    private func tangle() {
        guard !solved, mood != .tangled else { return }
        tracking = false
        mood = .tangled
        Haptics.tangled()
        Sound.shared.tangle()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { kittenVisible = true }
        // The first spool lost on a level with the gold thread on show cuts the thread (1.5):
        // the card says so and, once per level, offers the spool back.
        let cutsThread = threadAtStake && spools == GameView.spoolsPerLevel
        if !isDaily && spools > 0 {
            spools -= 1
            flashSpool(at: spools, gained: false)
        }
        if board.path.count == puzzle.solution.count - 1 { tangledAtLastHole = true }
        if cutsThread {
            threadCut = true
            progress.markTangleTipSeen()
            if RemoteValues.current.spoolRestoreAd && !restoredSpool {
                Track.spoolRestore("offered", level: levelNumber, thread: progress.data.goldThread)
            }
            withAnimation(.easeOut(duration: 0.25).delay(0.3)) { showTangleTip = true }
        } else if !isDaily && !progress.data.seenTangleTip {
            threadCut = false
            progress.markTangleTipSeen()
            withAnimation(.easeOut(duration: 0.25).delay(0.3)) { showTangleTip = true }
        }
        tangles += 1
        progress.recordTangle()
        Track.levelFail(level: isDaily ? nil : levelNumber, spoolsLeft: spools, kind: puzzle.kindLabel)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            board.rewindToLastButton()
            hintCells = []
            mood = .normal
            withAnimation(.easeIn(duration: 0.25)) { kittenVisible = false }
            saveRun()
        }
    }

    /// The spool in the top bar jolts and a "−1" (or "+1") rises from it.
    private func flashSpool(at index: Int, gained: Bool) {
        let fx = SpoolFx(index: index, gained: gained)
        spoolFx = fx
        withAnimation(.spring(response: 0.2, dampingFraction: 0.35)) { spoolFx?.pulse = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            guard spoolFx?.id == fx.id else { return }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { spoolFx?.pulse = false }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            if spoolFx?.id == fx.id { spoolFx = nil }
        }
    }

    private func restoreSpool() {
        guard !restoredSpool else { return }
        let thread = progress.data.goldThread
        let give = {
            restoredSpool = true
            let back = spools
            spools = min(GameView.spoolsPerLevel, spools + 1)
            if spools > back { flashSpool(at: back, gained: true) }
            Track.spoolRestore("restored", level: levelNumber, thread: thread)
            Haptics.number()
            withAnimation(.easeOut(duration: 0.2)) {
                showTangleTip = false
                threadCut = false
            }
            saveRun()
        }
        if store.noAds {
            Track.rewardedAd(reward: "spool", result: "free")
            give()
        } else {
            watchAd(reward: "spool", give)
        }
    }

    /// Takes back the last whole move. A line restored from an earlier session has no
    /// history yet, so Undo then removes one hole at a time.
    private func undo() {
        let before = board.path.count
        if let previous = history.popLast() {
            board.restore(previous)
        } else {
            board.undo()
        }
        Track.undo(level: isDaily ? nil : levelNumber, holes: board.path.count - before)
        undoneHoles += max(0, before - board.path.count)
        if undoneHoles >= Badges.undoHoles { progress.award(Badges.regret) }
        hintCells = []
        saveRun()
    }

    /// Restart can be undone like any other move.
    private func restart() {
        Track.levelRestart(level: isDaily ? nil : levelNumber, holes: board.path.count, kind: puzzle.kindLabel)
        remember(board.path)
        board.reset()
        hintCells = []
        saveRun()
    }

    private func hint() {
        guard !locked else { return }
        guard progress.useNeedle() else {
            Track.offerShown("needle_box", source: isDaily ? "daily" : "level")
            // From the second session, the empty box is where the ad questions may come.
            if !store.noAds && !ads.isStarted { ads.playerWantsRewarded() }
            withAnimation(.easeInOut(duration: 0.3)) { showNeedleBox = true }
            return
        }
        Track.hintUsed(level: isDaily ? nil : levelNumber, needlesLeft: progress.data.needles)
        // 1.5.1: once ever, the first needle that costs a gold stitch says so.
        if needleCostsGold && !progress.data.seenNeedleTip {
            progress.markNeedleTipSeen()
            withAnimation(.easeOut(duration: 0.25).delay(0.3)) { showNeedleTip = true }
        }
        if progress.data.needles == 0 {
            Track.needleBalanceZero(level: isDaily ? nil : levelNumber)
            // Once ever, right after the last needle: the box with the packs and No Ads.
            // No random offers anywhere else; the rewarded box stays as it is.
            if !UserDefaults.standard.bool(forKey: GameView.needleOfferKey) && !Ads.screenshotMode {
                UserDefaults.standard.set(true, forKey: GameView.needleOfferKey)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    guard !solved else { return }
                    Track.offerShown("needle_offer", source: "first_zero")
                    needleOffer = true
                    withAnimation(.easeInOut(duration: 0.3)) { showNeedleBox = true }
                }
            }
        }
        hintsUsed += 1
        remember(board.path)
        let added = board.applyHint(steps: 3)
        hintCells = Set(added)
        Haptics.number()
        saveRun()
        if board.isSolved { finish() }
    }

    private func saveRun() {
        guard !isDaily, !solved else { return }
        progress.saveRun(level: levelNumber, path: board.path, spools: spools)
    }

    // MARK: - Finish

    private func finish() {
        guard finalSeconds == nil else { return }
        let seconds = max(1, Int(Date().timeIntervalSince(startedAt)))
        finalSeconds = seconds
        hintCells = []
        tracking = false
        mood = .happy
        Haptics.solved()
        let firstSolve: Bool
        switch session {
        case .daily(let key): firstSolve = progress.result(for: key) == nil
        case .levels: firstSolve = levelNumber >= progress.data.level
        }
        switch session {
        case .daily(let key):
            let firstTime = progress.result(for: key) == nil
            progress.recordDaily(key: key, seconds: seconds, hints: hintsUsed, late: isLateDaily)
            if firstTime && isLateDaily {
                Track.dailyLate(seconds: seconds, needles: hintsUsed)
            } else if firstTime {
                GameCenter.shared.submitDaily(seconds: seconds, needles: hintsUsed)
                Track.dailyCompleted(seconds: seconds, needles: hintsUsed, streak: progress.streak())
                if progress.newTeyels > 0 { Track.teyelEarned(progress.newTeyels, holding: progress.data.teyels) }
            }
        case .levels:
            Track.levelCompleted(levelNumber, seconds: seconds, moves: moves, needles: hintsUsed,
                                 tangles: tangles, flawless: flawless, kind: puzzle.kindLabel)
            // 1.4: a hard or very hard patch pays needles and earns its gold stitch whatever the spools.
            // 1.5.1: only when finished without help (no needle, no restored spool).
            let boss = puzzle.kind.isBoss && firstSolve
            let grade = self.grade
            if progress.recordLevel(levelNumber, hints: hintsUsed, flawless: grade.goldStitch) {
                Track.chapterCompleted(chapter.number)
            }
            var bonus = 0
            var parts: [NeedleReward.Part] = []
            if boss {
                let paid = grade.bossNeedles(puzzle.kind)
                progress.addNeedles(paid)
                bonus += paid
                if paid > 0 {
                    let label = puzzle.kind == .veryhard ? String(localized: "Very hard patch") : String(localized: "Hard patch")
                    parts.append(NeedleReward.Part(label: label, amount: paid))
                }
                Analytics.signal("boss_reward", ["level": "\(levelNumber)", "kind": puzzle.kind.rawValue,
                                                 "needles": "\(paid)", "helped": grade.assisted ? "true" : "false"])
            }
            // 1.5: the gold thread follows the gold stitch, on first solves from level 10.
            var threadStep: GoldThreadStep? = nil
            if let step = progress.recordGoldThread(level: levelNumber, flawless: grade.keptSpools,
                                                    assisted: grade.assisted, firstTime: firstSolve,
                                                    paysNeedles: RemoteValues.current.goldThreadNeedles,
                                                    assistBreaks: RemoteValues.current.assistBreaksThread) {
                goldStep = step
                threadStep = step
                bonus += step.needles
                if step.needles > 0 {
                    parts.append(NeedleReward.Part(label: String(localized: "Gold thread \(step.after)"), amount: step.needles))
                }
                Track.goldThread(step, level: levelNumber)
            }
            patchTokens = PatchTokens.make(grade: grade, kind: puzzle.kind, firstSolve: firstSolve, step: threadStep)
            if bonus > 0 {
                let total = bonus
                let reasons = parts
                // After the patch buttons are sewn on (1.5.1), not over them.
                DispatchQueue.main.asyncAfter(deadline: .now() + revealDuration + 1.7) {
                    celebrate(total, parts: reasons)
                }
            }
        }
        GameCenter.shared.levelFinished(rows: puzzle.rows, cols: puzzle.cols, seconds: seconds,
                                        needles: hintsUsed, firstTime: firstSolve)
        // Moments that find a pin: the hour, the clock, a big board done fast, a near miss.
        // (Not in CI screenshot runs, whose clock is whatever the runner's is.)
        var todaysDaily: String? = nil
        if case .daily(let key) = session, !isLateDaily { todaysDaily = key }
        let moments = Ads.screenshotMode ? [] : Badges.moments(
            rows: puzzle.rows, cols: puzzle.cols, seconds: seconds, needles: hintsUsed,
            firstTime: firstSolve, tangledAtLastHole: tangledAtLastHole, dailyKey: todaysDaily)
        for id in moments { progress.award(id) }
        // The line turns into fabric from tail to head while the patch's tune plays.
        reveal = 0
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            withAnimation(.linear(duration: revealDuration)) { reveal = 1 }
        }
        playTune(startingIn: 0.05, spread: revealDuration)
        DispatchQueue.main.asyncAfter(deadline: .now() + revealDuration + 0.4) {
            // The review sheet only on this success screen, and only when no interstitial
            // is about to cover it. A win that will show an ad waits for a quieter one.
            let adWouldShow = reviewAdWouldShow
            let askReview = ReviewMoments.isDueNow(
                levelsSolved: progress.data.levelsSolved,
                level: isDaily ? nil : levelNumber,
                adWillShow: adWouldShow,
                competingPrompt: reviewCompetesWithAnotherAsk,
                screenshotMode: Ads.screenshotMode)
            let showCard = {
                // The full card for the daily, a chapter's last patch, a new sewing piece or the
                // one-time No Ads offer; otherwise a small panel under the stitched board.
                let full = isDaily || Chapter.isLastPatch(levelNumber) || !progress.newSewing.isEmpty
                    || (!store.noAds && levelNumber >= AdPolicy.firstInterstitialLevel && NoAdsOffer.isDue)
                if full {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { showPatch = true }
                } else {
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { showCompactPatch = true }
                    // 1.5: once, when the gold thread first grows to 2 or more on this small panel,
                    // a card over the board says what it is (a full card at 2 moves it to the next one).
                    if let step = goldStep, step.grew, step.after >= GoldThread.introAt, !progress.data.seenGoldThreadTip {
                        progress.markGoldThreadTipSeen()
                        withAnimation(.easeOut(duration: 0.25).delay(0.4)) { showGoldIntro = true }
                    }
                }
                if askReview { presentReviewAfterWin() }
            }
            // 1.3.1: the patch card always comes first. An interstitial may follow when
            // the player taps Next (see `next()`), never before the card.
            showCard()
        }
    }

    /// An interstitial is loaded and the rules would present it when this card's Next is tapped.
    private var reviewAdWouldShow: Bool {
        guard case .levels = session, !Chapter.isLastPatch(levelNumber) else { return false }
        return ads.interstitialWouldShow(level: levelNumber, noAds: store.noAds)
    }

    /// The one-time Remove ads offer already owns this screen, or it is the first session.
    private var reviewCompetesWithAnotherAsk: Bool {
        if PlaySession.isFirst { return true }
        if !isDaily, !store.noAds, levelNumber >= AdPolicy.firstInterstitialLevel, NoAdsOffer.isDue {
            return true
        }
        return false
    }

    /// Apple's sheet, once the stitched patch is on screen. Skipped if the player
    /// has already moved on or left the app, so the ask stays available for a later win.
    private func presentReviewAfterWin() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            guard showPatch || showCompactPatch else { return }
            guard UIApplication.shared.applicationState == .active else { return }
            ReviewMoments.markAsked()
            requestReview()
        }
    }

    /// The tune button on a finished patch (20 replays find a secret pin).
    private func replayTune() {
        progress.countTunePlay()
        playTune(startingIn: 0, spread: revealDuration)
    }

    /// A tap on the napping Düğüm: he opens his eyes and settles again (10 taps find a secret pin).
    private func petKitten() {
        guard !kittenAwake else { return }
        Haptics.step()
        withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) { kittenAwake = true }
        progress.petKitten()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            withAnimation(.easeInOut(duration: 0.3)) { kittenAwake = false }
        }
    }

    private func playTune(startingIn start: Double, spread: Double) {
        let notes = PatchDesign.melody(for: puzzle)
        let indices = PatchDesign.buttonIndices(for: puzzle)
        let count = Double(max(1, puzzle.solution.count))
        var sequence: [(midi: Int, delay: Double)] = []
        for (k, note) in notes.enumerated() where k < indices.count {
            sequence.append((midi: note, delay: start + spread * Double(indices[k] + 1) / count))
        }
        Sound.shared.sequence(sequence)
    }

    private func next() {
        // Level 1 for a new player: the prologue, then level 2 (1.3.1).
        if !isDaily, levelNumber == 1, !progress.data.seenPrologue, !showPrologue {
            showPrologue = true
            return
        }
        if !isDaily, Chapter.isLastPatch(levelNumber), !showChapter, !showMemory {
            withAnimation(.easeInOut(duration: 0.35)) {
                showPatch = false
                showCompactPatch = false
                if Memories.has(chapter) {
                    showMemory = true
                } else {
                    showChapter = true
                }
            }
            return
        }
        // An interstitial may come here, after the patch card, on Next. Never after a
        // chapter's last patch (the memory comes instead) or a daily.
        let following = levelNumber + 1
        if case .levels = session {
            ads.interstitialThen(level: levelNumber, noAds: store.noAds) { load(level: following) }
        } else {
            load(level: following)
        }
    }

    private func load(level: Int) {
        guard let nextPuzzle = PackStore.shared.level(level) else { return }
        ads.prepareIfNeeded()
        ads.levelOpened(level, noAds: store.noAds)
        levelNumber = level
        board = PathBoard(puzzle: nextPuzzle)
        history = []
        touchStartLine = nil
        pendingCut = nil
        spools = GameView.spoolsPerLevel
        tangles = 0
        undoneHoles = 0
        tangledAtLastHole = false
        moves = 0
        needleOffer = false
        Track.levelStarted(level, tier: nextPuzzle.tier.rawValue, kind: nextPuzzle.kindLabel)
        finalSeconds = nil
        hintsUsed = 0
        hintCells = []
        reveal = 0
        mood = .normal
        kittenVisible = false
        startedAt = Date()
        showTangleTip = false
        askReminder = false
        goldStep = nil
        patchTokens = []
        spoolFx = nil
        showGoldIntro = false
        threadCut = false
        restoredSpool = false
        showNeedleTip = false
        offerHardIntro()
        withAnimation(.easeInOut(duration: 0.3)) {
            showPatch = false
            showCompactPatch = false
            showChapter = false
            showMemory = false
        }
    }

    private func clock(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

/// Thin progress bar of thread.
struct ThreadBar: View {
    let fraction: Double
    let color: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.grid)
                Capsule().fill(color).frame(width: geo.size.width * CGFloat(max(0, min(1, fraction))))
            }
        }
        .frame(height: 8)
    }
}

/// Bottom card used for the needle-box moment.
struct OverlayCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack {
            Spacer()
            content
                .padding(24)
                .frame(maxWidth: .infinity)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
        }
    }
}

/// A spool just lost or brought back (1.5.1).
struct SpoolFx: Equatable {
    let id = UUID()
    let index: Int
    let gained: Bool
    var pulse = false
}

/// "−1" dropping from a lost spool, "+1" rising into a spool brought back.
struct SpoolDelta: View {
    let gained: Bool
    @State private var moved = false

    var body: some View {
        Text(verbatim: gained ? "+1" : "−1")
            .font(Theme.ui(14, .heavy))
            .foregroundStyle(gained ? Theme.sageDark : Theme.yarnDark)
            .fixedSize()
            .offset(y: gained ? (moved ? 4 : 28) : (moved ? 36 : 16))
            .opacity(moved ? 0 : 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                withAnimation(.easeOut(duration: 0.95)) { moved = true }
            }
    }
}

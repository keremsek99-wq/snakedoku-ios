import SwiftUI

enum Route: Hashable {
    case daily(String)
    case level(Int)
    case scene(Int, DebugScene)
    case album
}

/// Home is Nine's wall: this chapter's quilt and one big button to keep stitching.
struct HomeView: View {
    @EnvironmentObject private var progress: ProgressStore
    @State private var routes: [Route]
    @State private var showSettings = false
    @State private var showHowTo = false
    @State private var showPrologue: Bool
    @State private var checkedPrologue = false

    init(initialRoutes: [Route] = [], prologue: Bool = false) {
        _routes = State(initialValue: initialRoutes)
        _showPrologue = State(initialValue: prologue)
    }

    private var todayKey: String { PackStore.dayKey(Date()) }
    private var nextLevel: Int { progress.data.level }
    private var chapter: Chapter { Chapter(level: nextLevel) }
    private var stitched: Int { max(0, min(Chapter.size, nextLevel - chapter.firstLevel)) }

    var body: some View {
        NavigationStack(path: $routes) {
            ScrollView {
                VStack(spacing: 0) {
                    topBar
                    header
                    quilt
                    progressLine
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
                            showHowTo = true
                        } label: {
                            Label("How to play", systemImage: "questionmark.circle")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 14)
                    .padding(.bottom, 24)
                }
            }
            .background(Theme.paper.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .daily(let key):
                    GameView(session: .daily(key: key))
                case .level(let n):
                    GameView(session: .levels, startLevel: n)
                case .scene(let n, let scene):
                    GameView(session: .levels, startLevel: n, debugScene: scene)
                case .album:
                    AlbumView()
                }
            }
        }
        .tint(Theme.yarnDark)
        .sheet(isPresented: $showSettings) {
            SettingsView(onReplayStory: {
                showSettings = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { showPrologue = true }
            })
            .environmentObject(progress)
        }
        .sheet(isPresented: $showHowTo) {
            HowToPlayView()
        }
        .fullScreenCover(isPresented: $showPrologue) {
            PrologueView(onDone: finishPrologue)
        }
        .onAppear {
            guard !checkedPrologue else { return }
            checkedPrologue = true
            if !progress.data.seenPrologue && routes.isEmpty { showPrologue = true }
        }
    }

    private var topBar: some View {
        HStack {
            TopBarButton(symbol: "gearshape", label: "Settings") { showSettings = true }
            Spacer()
            Text("Purl")
                .font(Theme.title(30))
                .foregroundStyle(Theme.yarnDark)
            Spacer()
            TopBarButton(symbol: "calendar",
                         label: progress.result(for: todayKey) == nil ? "Today's patch, not stitched yet" : "Today's patch, stitched",
                         dot: progress.result(for: todayKey) == nil) {
                routes.append(.daily(todayKey))
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Chapter \(chapter.number)".uppercased())
                .font(Theme.ui(13, .heavy))
                .tracking(1.4)
                .foregroundStyle(Theme.quiet)
            Text(chapter.title)
                .font(Theme.title(28))
                .foregroundStyle(Theme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
        .padding(.top, 18)
    }

    private var quilt: some View {
        QuiltView(chapter: chapter, nextLevel: nextLevel)
            .overlay(alignment: .topTrailing) {
                ArtView.purlPeek()
                    .frame(width: 74, height: 60)
                    .offset(x: 26, y: -40)
            }
            .padding(.top, 16)
    }

    private var progressLine: some View {
        VStack(spacing: 8) {
            HStack {
                Text("\(stitched) of \(Chapter.size) patches")
                Spacer()
                Text("A memory waits at \(Chapter.size)")
            }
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

/// Every chapter quilt so far.
struct AlbumView: View {
    @EnvironmentObject private var progress: ProgressStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let current = Chapter(level: progress.data.level)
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
                ForEach(Array((1...current.number).reversed()), id: \.self) { n in
                    let chapter = Chapter(number: n)
                    let done = max(0, min(Chapter.size, progress.data.level - chapter.firstLevel))
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Chapter \(n) · \(done) of \(Chapter.size)".uppercased())
                            .font(Theme.ui(12, .heavy))
                            .tracking(1.3)
                            .foregroundStyle(Theme.quiet)
                        Text(chapter.title)
                            .font(Theme.title(22))
                            .foregroundStyle(Theme.ink)
                        QuiltView(chapter: chapter, nextLevel: progress.data.level, cell: 40, gap: 4)
                            .frame(maxWidth: .infinity)
                    }
                    .padding(.top, 26)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 30)
        }
        .background(Theme.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}

struct SettingsView: View {
    let onReplayStory: () -> Void

    @EnvironmentObject var progress: ProgressStore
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
                }
                Section {
                    Button("Watch the story again", action: onReplayStory)
                    LabeledContent("Needles in the box", value: "\(progress.data.needles)")
                    LabeledContent("Patches stitched", value: "\(progress.data.levelsSolved)")
                }
                Section {
                    LabeledContent("Version", value: version)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.paper)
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
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("How to play")
                    .font(Theme.title(28))
                    .foregroundStyle(Theme.ink)
                Spacer()
                TopBarButton(symbol: "xmark", label: "Close") { dismiss() }
            }
            rule("1", "Start on button 1 and drag. Purl is the yarn.")
            rule("2", "Sew the buttons in order: 1, 2, 3…")
            rule("3", "Pass through every hole once and finish on the last button.")
            rule("—", "Dashed seams can't be crossed. Drag back over the yarn to undo.")
            rule("!", "If Purl runs out of holes, the yarn tangles and a spool is used.")
            rule("✦", "Each finished level becomes a patch in Nine's quilt.")
            Spacer()
        }
        .padding(24)
        .background(Theme.paper.ignoresSafeArea())
        .presentationDetents([.medium, .large])
    }

    private func rule(_ mark: String, _ text: String) -> some View {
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

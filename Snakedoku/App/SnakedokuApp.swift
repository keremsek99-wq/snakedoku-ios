import SwiftUI

@main
struct SnakedokuApp: App {
    @StateObject private var progress: ProgressStore
    @Environment(\.scenePhase) private var scenePhase
    private let firstRoutes: [Route]

    init() {
        let store = SnakedokuApp.makeProgress()
        _progress = StateObject(wrappedValue: store)
        if !Ads.screenshotMode { PlaySession.coldLaunch(levelsSolved: store.data.levelsSolved) }
        // 1.3.1: a new player opens straight into level 1. No menu, no prologue first.
        let debug = SnakedokuApp.debugRoutes()
        if debug.isEmpty && !Ads.screenshotMode && store.data.levelsSolved == 0 && !store.data.seenPrologue {
            firstRoutes = [.level(store.data.level)]
        } else {
            firstRoutes = debug
        }
        Analytics.start()
        RemoteConfig.refresh()
        NotificationRouter.shared.install()
        Ads.shared.attach(store)
    }

    var body: some Scene {
        WindowGroup {
            HomeView(initialRoutes: firstRoutes, prologue: SnakedokuApp.debugPrologue(),
                     settings: SnakedokuApp.debugSettings())
                .environmentObject(progress)
                .preferredColorScheme(.light)
                .onChange(of: scenePhase) { _, phase in
                    // Reminders always count from the last visit.
                    if phase == .background {
                        Reminders.reschedule(progress)
                        PlaySession.wentToBackground()
                    }
                    if phase == .active {
                        PlaySession.becameActive()
                        // A launch that asked before the app was active retries once it is.
                        Ads.shared.prepareIfNeeded()
                    }
                }
        }
    }

    /// Debug launch arguments for CI screenshots:
    ///   -seedState empty|sample
    ///   -screen home|prologue|settings|level|tangle|spools|needlebox|patch|chapter|memory|daily|dailydone|album|threads
///   -spoolsLeft N (patch scene), -noAdsOwned YES, -dailyDone YES (sample: today stitched)
///   -screen latedaily|latedone (a missed day, 7 days back), needleshop
    ///   -memoryFrame N, -prologueScene N
    ///   -sewingTab threads|needles|buttons|thimbles|kitten|pins, -wear id,id|all, -demoNewPiece id
    ///   -pins id,id|all|secrets, -demoBadge id, -screen pins, -exportBadgeArt YES
    ///   -level N
    private static func makeProgress() -> ProgressStore {
        #if DEBUG
        let defaults = UserDefaults.standard
        switch defaults.string(forKey: "seedState") {
        case "empty":
            return ProgressStore(fileURL: nil, seed: ProgressData())
        case "sample":
            var data = ProgressData()
            data.level = 64
            data.levelsSolved = 63
            data.seenPrologue = true
            // A few gold-stitched patches in the current quilt (chapter 3: levels 49–72).
            data.flawless = [49, 50, 52, 53, 56, 58, 61, 62]
            let calendar = Calendar.current
            for offset in 1...6 {
                if let day = calendar.date(byAdding: .day, value: -offset, to: Date()) {
                    data.daily[PackStore.dayKey(day)] = DailyResult(seconds: 70 + offset * 9, hints: 0)
                }
            }
            if defaults.bool(forKey: "dailyDone") {
                data.daily[PackStore.dayKey(Date())] = DailyResult(seconds: 94, hints: 0)
            }
            let store = ProgressStore(fileURL: nil, seed: data)
            // CI shots of the sewing box: -wear needle.moon,buttons.buoy,kitten.crown -demoNewPiece needle.brass
            if let wear = defaults.string(forKey: "wear") {
                let ids = wear == "all" ? SewingBox.all.map(\.id) : wear.split(separator: ",").map(String.init)
                store.debugWear(ids)
            }
            if let id = defaults.string(forKey: "demoNewPiece"), let item = SewingBox.find(id) {
                store.newSewing = SewingUpdate(items: [item], bonusNeedles: 0)
            }
            // Pincushion shots: -pins id,id|all|secrets (owned), -demoBadge id (the note on top).
            if let pins = defaults.string(forKey: "pins") {
                let ids: [String]
                switch pins {
                case "all": ids = Badges.all.map(\.id)
                case "secrets": ids = Badges.secrets.map(\.id)
                default: ids = pins.split(separator: ",").map(String.init)
                }
                store.debugPins(ids)
            }
            if let id = defaults.string(forKey: "demoBadge"), let badge = Badges.find(id) {
                store.newBadges = [badge]
            }
            return store
        default:
            break
        }
        #endif
        return ProgressStore()
    }

    private static func debugRoutes() -> [Route] {
        #if DEBUG
        let defaults = UserDefaults.standard
        let level = max(1, defaults.integer(forKey: "level"))
        switch defaults.string(forKey: "screen") {
        case "daily": return [.daily(PackStore.dayKey(Date()))]
        case "level": return [.level(level)]
        case "tangle": return [.scene(level, .tangle)]
        case "spools": return [.scene(level, .spools)]
        case "needlebox": return [.scene(level, .needleBox)]
        case "patch": return [.scene(level, .patch)]
        case "chapter": return [.scene(level, .chapter)]
        case "album": return [.album]
        case "threads": return [.threads]
        case "noads": return [.noAds]
        case "memory": return [.scene(level, .memory)]
        case "midway": return [.scene(level, .midway)]
        case "knock": return [.scene(level, .knock)]
        case "firstlaunch": return [.level(1)]
        case "reward": return [.scene(level, .reward)]
        case "dailydone": return [.dailyScene(PackStore.dayKey(Date()), .patch)]
        case "latedaily": return [.daily(PackStore.dayKey(Date().addingTimeInterval(-7 * 86_400)))]
        case "latedone": return [.dailyScene(PackStore.dayKey(Date().addingTimeInterval(-7 * 86_400)), .patch)]
        case "needleshop": return [.needleShop]
        case "pins": return [.pins]
        default: return []
        }
        #else
        return []
        #endif
    }

    private static func debugSettings() -> Bool {
        #if DEBUG
        return UserDefaults.standard.string(forKey: "screen") == "settings"
        #else
        return false
        #endif
    }

    private static func debugPrologue() -> Bool {
        #if DEBUG
        return UserDefaults.standard.string(forKey: "screen") == "prologue"
        #else
        return false
        #endif
    }
}

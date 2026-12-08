import SwiftUI

@main
struct SnakedokuApp: App {
    @StateObject private var progress = SnakedokuApp.makeProgress()

    init() {
        Analytics.start()
    }

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if let layout = UserDefaults.standard.string(forKey: "eventLayout") {
                EventArtView(landscape: layout == "card")
            } else {
                home
            }
            #else
            home
            #endif
        }
    }

    private var home: some View {
        HomeView(initialRoutes: SnakedokuApp.debugRoutes(), prologue: SnakedokuApp.debugPrologue(),
                 settings: SnakedokuApp.debugSettings())
            .environmentObject(progress)
            .preferredColorScheme(.light)
    }

    /// Debug launch arguments for CI screenshots:
    ///   -seedState empty|sample
    ///   -screen home|prologue|settings|level|tangle|spools|patch|chapter|memory|daily|dailydone|album|threads
    ///   -memoryFrame N, -prologueScene N
    ///   -sewingTab threads|needles|buttons|thimbles|kitten, -wear id,id|all, -demoNewPiece id
    ///   -level N
    ///   -eventLayout card|details (App Store In-App Event artwork, no UI)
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
            let calendar = Calendar.current
            for offset in 1...6 {
                if let day = calendar.date(byAdding: .day, value: -offset, to: Date()) {
                    data.daily[PackStore.dayKey(day)] = DailyResult(seconds: 70 + offset * 9, hints: 0)
                }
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
        case "patch": return [.scene(level, .patch)]
        case "chapter": return [.scene(level, .chapter)]
        case "album": return [.album]
        case "threads": return [.threads]
        case "noads": return [.noAds]
        case "memory": return [.scene(level, .memory)]
        case "midway": return [.scene(level, .midway)]
        case "dailydone": return [.dailyScene(PackStore.dayKey(Date()), .patch)]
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

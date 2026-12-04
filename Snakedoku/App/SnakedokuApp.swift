import SwiftUI

@main
struct SnakedokuApp: App {
    @StateObject private var progress = SnakedokuApp.makeProgress()

    var body: some Scene {
        WindowGroup {
            HomeView(initialRoutes: SnakedokuApp.debugRoutes())
                .environmentObject(progress)
        }
    }

    /// Debug launch arguments for CI screenshots:
    ///   -seedState empty|sample   -screen home|daily|level|solved   -level N
    private static func makeProgress() -> ProgressStore {
        #if DEBUG
        let defaults = UserDefaults.standard
        switch defaults.string(forKey: "seedState") {
        case "empty":
            return ProgressStore(fileURL: nil, seed: ProgressData())
        case "sample":
            var data = ProgressData()
            data.level = 37
            data.levelsSolved = 36
            let calendar = Calendar.current
            for offset in 1...6 {
                if let day = calendar.date(byAdding: .day, value: -offset, to: Date()) {
                    data.daily[PackStore.dayKey(day)] = DailyResult(seconds: 70 + offset * 9, hints: 0)
                }
            }
            return ProgressStore(fileURL: nil, seed: data)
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
        case "level": return [.levels(level)]
        case "solved": return [.solvedLevel(level)]
        default: return []
        }
        #else
        return []
        #endif
    }
}

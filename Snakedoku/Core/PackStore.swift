import Foundation

/// Bundled puzzles: the level ladder and one daily puzzle per calendar day.
final class PackStore {
    static let shared = PackStore()

    let levels: [Puzzle]
    let dailies: [String: Puzzle]
    let dailyKeys: [String]

    init(bundle: Bundle = .main) {
        levels = PackStore.decodeLevels(bundle)
        let days = PackStore.decodeDays(bundle)
        var map: [String: Puzzle] = [:]
        var keys: [String] = []
        for (key, puzzle) in days {
            map[key] = puzzle
            keys.append(key)
        }
        dailies = map
        dailyKeys = keys
    }

    /// 1-based. Past the end of the bundled ladder the ladder repeats from level 201.
    func level(_ number: Int) -> Puzzle? {
        guard !levels.isEmpty else { return nil }
        let n = max(1, number)
        if n <= levels.count { return levels[n - 1] }
        let loopStart = min(200, levels.count - 1)
        let span = levels.count - loopStart
        return levels[loopStart + (n - 1 - loopStart) % span]
    }

    /// The daily patch changes at 00:00 UTC for everyone, the same moment the
    /// Game Center daily leaderboard resets.
    static let dailyCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }()

    func daily(for date: Date, calendar: Calendar = PackStore.dailyCalendar) -> Puzzle? {
        let key = PackStore.dayKey(date, calendar: calendar)
        if let puzzle = dailies[key] { return puzzle }
        guard !dailyKeys.isEmpty else { return nil }
        // Past the bundled range: a stable pick so everyone still shares one puzzle.
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let seed = (parts.year ?? 0) * 372 + (parts.month ?? 0) * 31 + (parts.day ?? 0)
        return dailies[dailyKeys[seed % dailyKeys.count]]
    }

    /// The puzzle for a "yyyy-MM-dd" key (the same fallback as `daily(for:)`).
    func daily(forKey key: String, calendar: Calendar = PackStore.dailyCalendar) -> Puzzle? {
        if let puzzle = dailies[key] { return puzzle }
        guard let date = PackStore.date(fromKey: key, calendar: calendar) else { return nil }
        return daily(for: date, calendar: calendar)
    }

    static func date(fromKey key: String, calendar: Calendar = PackStore.dailyCalendar) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }

    /// "December 5" style label for a day key, read in UTC so it matches the key.
    static func displayDay(_ key: String, wide: Bool = true) -> String {
        guard let date = PackStore.date(fromKey: key) else { return key }
        var style = Date.FormatStyle.dateTime.day().locale(AppLocale.current)
        style = wide ? style.month(.wide) : style.month(.abbreviated)
        style.timeZone = PackStore.dailyCalendar.timeZone
        return date.formatted(style)
    }

    static func dayKey(_ date: Date, calendar: Calendar = PackStore.dailyCalendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private static func decodeLevels(_ bundle: Bundle) -> [Puzzle] {
        guard let url = bundle.url(forResource: "levels", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(LevelPackFile.self, from: data) else { return [] }
        return file.levels.compactMap { $0.puzzle() }
    }

    private static func decodeDays(_ bundle: Bundle) -> [(String, Puzzle)] {
        guard let url = bundle.url(forResource: "daily", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(DailyPackFile.self, from: data) else { return [] }
        var out: [(String, Puzzle)] = []
        for record in file.days {
            if let date = record.date, let puzzle = record.puzzle() {
                out.append((date, puzzle))
            }
        }
        return out
    }
}

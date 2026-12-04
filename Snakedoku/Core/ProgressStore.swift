import Foundation

struct DailyResult: Codable, Equatable {
    var seconds: Int
    var hints: Int
}

struct ProgressData: Codable, Equatable {
    /// Next level to play (1-based).
    var level: Int = 1
    var levelsSolved: Int = 0
    var hintsUsed: Int = 0
    /// "yyyy-MM-dd" -> first result of that day's puzzle.
    var daily: [String: DailyResult] = [:]
}

/// Progress lives in one JSON file in Application Support. No accounts, no server.
final class ProgressStore: ObservableObject {
    @Published private(set) var data: ProgressData
    private let fileURL: URL?

    init(fileURL: URL? = ProgressStore.defaultURL(), seed: ProgressData? = nil) {
        self.fileURL = fileURL
        if let seed {
            data = seed
        } else if let fileURL,
                  let raw = try? Data(contentsOf: fileURL),
                  let decoded = try? JSONDecoder().decode(ProgressData.self, from: raw) {
            data = decoded
        } else {
            data = ProgressData()
        }
    }

    static func defaultURL() -> URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("progress.json")
    }

    func recordLevel(_ number: Int, hints: Int) {
        if number >= data.level { data.level = number + 1 }
        data.levelsSolved += 1
        data.hintsUsed += hints
        save()
    }

    func recordDaily(key: String, seconds: Int, hints: Int) {
        if data.daily[key] == nil {
            data.daily[key] = DailyResult(seconds: seconds, hints: hints)
        }
        data.hintsUsed += hints
        save()
    }

    func result(for key: String) -> DailyResult? {
        data.daily[key]
    }

    /// Consecutive solved days ending today, or ending yesterday if today is still open.
    func streak(today: Date = Date(), calendar: Calendar = .current) -> Int {
        var day = calendar.startOfDay(for: today)
        if data.daily[PackStore.dayKey(day, calendar: calendar)] == nil {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var count = 0
        while data.daily[PackStore.dayKey(day, calendar: calendar)] != nil {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    private func save() {
        guard let fileURL else { return }
        if let raw = try? JSONEncoder().encode(data) {
            try? raw.write(to: fileURL, options: .atomic)
        }
    }
}

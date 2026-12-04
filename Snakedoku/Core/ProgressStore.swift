import Foundation

struct DailyResult: Codable, Equatable {
    var seconds: Int
    var hints: Int
}

/// A level left half-stitched, so the app reopens where the player stopped.
struct SavedRun: Codable, Equatable {
    var level: Int
    var path: [Int]
    var spools: Int
}

struct ProgressData: Codable, Equatable {
    /// Next level to play (1-based).
    var level: Int = 1
    var levelsSolved: Int = 0
    var hintsUsed: Int = 0
    /// "yyyy-MM-dd" -> first result of that day's puzzle.
    var daily: [String: DailyResult] = [:]
    /// Needle hints in the box.
    var needles: Int = ProgressData.startingNeedles
    var seenPrologue: Bool = false
    var run: SavedRun? = nil
    /// Id of Purl's chosen yarn colour.
    var yarn: String = Yarn.terracotta.id

    static let startingNeedles = 3
    static let needlesPerChapter = 3

    init() {}

    /// Every key is optional so files written by older builds still load.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        level = try c.decodeIfPresent(Int.self, forKey: .level) ?? 1
        levelsSolved = try c.decodeIfPresent(Int.self, forKey: .levelsSolved) ?? 0
        hintsUsed = try c.decodeIfPresent(Int.self, forKey: .hintsUsed) ?? 0
        daily = try c.decodeIfPresent([String: DailyResult].self, forKey: .daily) ?? [:]
        needles = try c.decodeIfPresent(Int.self, forKey: .needles) ?? ProgressData.startingNeedles
        seenPrologue = try c.decodeIfPresent(Bool.self, forKey: .seenPrologue) ?? false
        run = try c.decodeIfPresent(SavedRun.self, forKey: .run)
        yarn = try c.decodeIfPresent(String.self, forKey: .yarn) ?? Yarn.terracotta.id
    }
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

    /// Records a solved level. Finishing a chapter's last patch fills the needle box.
    /// Returns true when this solve completed a chapter for the first time.
    @discardableResult
    func recordLevel(_ number: Int, hints: Int) -> Bool {
        let firstTime = number >= data.level
        if firstTime { data.level = number + 1 }
        data.levelsSolved += 1
        data.hintsUsed += hints
        if data.run?.level == number { data.run = nil }
        let completedChapter = firstTime && Chapter.isLastPatch(number)
        if completedChapter { data.needles += ProgressData.needlesPerChapter }
        save()
        return completedChapter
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

    /// Takes one needle from the box. False when the box is empty.
    func useNeedle() -> Bool {
        guard data.needles > 0 else { return false }
        data.needles -= 1
        save()
        return true
    }

    func addNeedles(_ count: Int) {
        data.needles += max(0, count)
        save()
    }

    /// Purl's yarn: the chosen one if owned, terracotta otherwise.
    var yarn: Yarn {
        let chosen = Yarn.find(data.yarn)
        return chosen.isOwned(nextLevel: data.level) ? chosen : .terracotta
    }

    func chooseYarn(_ yarn: Yarn) {
        guard yarn.isOwned(nextLevel: data.level), data.yarn != yarn.id else { return }
        data.yarn = yarn.id
        save()
    }

    func markPrologueSeen() {
        guard !data.seenPrologue else { return }
        data.seenPrologue = true
        save()
    }

    func saveRun(level: Int, path: [Int], spools: Int) {
        let run = SavedRun(level: level, path: path, spools: spools)
        guard data.run != run else { return }
        data.run = path.count > 1 || spools < 3 ? run : nil
        save()
    }

    func savedRun(for level: Int) -> SavedRun? {
        guard let run = data.run, run.level == level else { return nil }
        return run
    }

    /// Consecutive solved days ending today, or ending yesterday if today is still open.
    func streak(today: Date = Date(), calendar: Calendar = PackStore.dailyCalendar) -> Int {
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

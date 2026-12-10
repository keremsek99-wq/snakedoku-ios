import Foundation

struct DailyResult: Codable, Equatable {
    var seconds: Int
    var hints: Int
    /// Stitched on a later day from the album (1.3): fills the month quilt, but
    /// never counts toward the streak or the leaderboard.
    var late: Bool? = nil

    var isLate: Bool { late == true }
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
    /// Sewing box (1.2): ids of earned items; kept even if a rule changes later.
    var sewing: Set<String> = []
    /// Ids the player has already seen in the box (for the "new" dot).
    var sewingSeen: Set<String> = []
    /// Worn item per wearable slot (SewingSlot raw value → item id).
    var equipped: [String: String] = [:]
    /// Slots whose set bonus was paid, so it is paid once.
    var sewingBonus: Set<String> = []
    /// First-time solves without a needle (counted from 1.2 on).
    var noNeedleSolves: Int = 0
    /// Times Purl got tangled (counted from 1.2 on).
    var tangles: Int = 0
    /// Levels finished with all three spools (counted from 1.2.2 on): a gold stitch in the quilt.
    var flawless: Set<Int> = []
    /// No Ads owners open needle boxes without an ad: the day of the last free box and how many that day.
    var freeBoxDay: String = ""
    var freeBoxes: Int = 0
    /// The first tangle explains itself once (1.3).
    var seenTangleTip: Bool = false
    /// Needle pack transactions already delivered, so none is paid out twice (1.3).
    var deliveredPurchases: Set<String> = []

    static let startingNeedles = 3
    static let needlesPerChapter = 3
    /// Needles in a fresh box, whether it comes from an ad or free with No Ads.
    static let needlesPerBox = 2
    /// Free boxes a No Ads owner can open per day (the daily puzzle's day, UTC).
    static let freeBoxesPerDay = 3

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
        sewing = try c.decodeIfPresent(Set<String>.self, forKey: .sewing) ?? []
        sewingSeen = try c.decodeIfPresent(Set<String>.self, forKey: .sewingSeen) ?? []
        equipped = try c.decodeIfPresent([String: String].self, forKey: .equipped) ?? [:]
        sewingBonus = try c.decodeIfPresent(Set<String>.self, forKey: .sewingBonus) ?? []
        noNeedleSolves = try c.decodeIfPresent(Int.self, forKey: .noNeedleSolves) ?? 0
        tangles = try c.decodeIfPresent(Int.self, forKey: .tangles) ?? 0
        flawless = try c.decodeIfPresent(Set<Int>.self, forKey: .flawless) ?? []
        freeBoxDay = try c.decodeIfPresent(String.self, forKey: .freeBoxDay) ?? ""
        freeBoxes = try c.decodeIfPresent(Int.self, forKey: .freeBoxes) ?? 0
        seenTangleTip = try c.decodeIfPresent(Bool.self, forKey: .seenTangleTip) ?? false
        deliveredPurchases = try c.decodeIfPresent(Set<String>.self, forKey: .deliveredPurchases) ?? []
    }
}

/// What one check of the sewing box turned up.
struct SewingUpdate: Equatable {
    var items: [SewingItem] = []
    var bonusNeedles = 0
    var isEmpty: Bool { items.isEmpty && bonusNeedles == 0 }
}

/// Progress lives in one JSON file in Application Support. No accounts, no server.
final class ProgressStore: ObservableObject {
    @Published private(set) var data: ProgressData
    /// Items earned since the UI last showed them (reward card); cleared by the UI.
    @Published var newSewing = SewingUpdate()
    /// Pieces an earlier version's progress earned, found at launch; one note on the home screen.
    @Published var waitingInBox = SewingUpdate()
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
        // Players coming from 1.0/1.1 get what their progress already earned.
        // Shown as one "waiting in the box" note, not as a card per item.
        waitingInBox = refreshSewing(announce: false)
    }

    static func defaultURL() -> URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("progress.json")
    }

    /// Records a solved level. Finishing a chapter's last patch fills the needle box.
    /// `flawless`: no spool was lost, so the patch gets a gold stitch (kept on later replays).
    /// Returns true when this solve completed a chapter for the first time.
    @discardableResult
    func recordLevel(_ number: Int, hints: Int, flawless: Bool = false) -> Bool {
        let firstTime = number >= data.level
        if firstTime { data.level = number + 1 }
        data.levelsSolved += 1
        data.hintsUsed += hints
        if firstTime && hints == 0 { data.noNeedleSolves += 1 }
        if flawless { data.flawless.insert(number) }
        if data.run?.level == number { data.run = nil }
        let completedChapter = firstTime && Chapter.isLastPatch(number)
        if completedChapter { data.needles += ProgressData.needlesPerChapter }
        save()
        refreshSewing()
        return completedChapter
    }

    /// `late`: a missed day stitched from the album; it fills the month quilt only.
    func recordDaily(key: String, seconds: Int, hints: Int, late: Bool = false) {
        if data.daily[key] == nil {
            data.daily[key] = DailyResult(seconds: seconds, hints: hints, late: late ? true : nil)
        }
        data.hintsUsed += hints
        save()
        refreshSewing()
    }

    func recordTangle() {
        data.tangles += 1
        save()
        refreshSewing()
    }

    // MARK: Sewing box

    /// Adds every item the progress now earns and pays each completed set's bonus once.
    /// With `announce`, new items also go to `newSewing` for the reward card.
    @discardableResult
    func refreshSewing(announce: Bool = true) -> SewingUpdate {
        let earned = SewingBox.earned(by: SewingBox.stats(from: data))
        let fresh = earned.subtracting(data.sewing)
        var update = SewingUpdate()
        if !fresh.isEmpty {
            data.sewing.formUnion(fresh)
            // Starting items are never news.
            let starters = Set(SewingBox.all.filter { $0.rule == .start }.map(\.id))
            data.sewingSeen.formUnion(fresh.intersection(starters))
            update.items = SewingBox.all.filter { fresh.contains($0.id) && !starters.contains($0.id) }
        }
        for slot in SewingBox.completeSlots(owned: data.sewing) where !data.sewingBonus.contains(slot.rawValue) {
            data.sewingBonus.insert(slot.rawValue)
            data.needles += SewingBox.needlesPerSet
            update.bonusNeedles += SewingBox.needlesPerSet
        }
        guard !fresh.isEmpty || update.bonusNeedles > 0 else { return update }
        save()
        if announce && !update.isEmpty {
            newSewing.items += update.items
            newSewing.bonusNeedles += update.bonusNeedles
        }
        return update
    }

    /// All 28 pieces: Nine signs the home quilt.
    var sewingComplete: Bool { SewingBox.all.allSatisfy(owns) }

    func owns(_ item: SewingItem) -> Bool {
        item.rule == .start || data.sewing.contains(item.id)
    }

    /// The item worn in a slot: the chosen one if owned, else the starting one (none for the kitten).
    func equipped(_ slot: SewingSlot) -> SewingItem? {
        if let id = data.equipped[slot.rawValue], let item = SewingBox.find(id), item.slot == slot, owns(item) {
            return item
        }
        return SewingBox.defaultItem(for: slot)
    }

    /// Wears an owned item; nil takes the kitten's accessory off.
    func equip(_ item: SewingItem?, in slot: SewingSlot) {
        guard slot.isWearable else { return }
        if let item {
            guard item.slot == slot, owns(item), data.equipped[slot.rawValue] != item.id else { return }
            data.equipped[slot.rawValue] = item.id
        } else {
            guard data.equipped[slot.rawValue] != nil else { return }
            data.equipped[slot.rawValue] = nil
        }
        save()
    }

    /// Earned items not yet seen in the box.
    var unseenSewing: [SewingItem] {
        SewingBox.all.filter { data.sewing.contains($0.id) && !data.sewingSeen.contains($0.id) }
    }

    #if DEBUG
    /// Screenshots only: owns and wears the given items.
    func debugWear(_ ids: [String]) {
        for id in ids {
            guard let item = SewingBox.find(id) else { continue }
            data.sewing.insert(id)
            data.sewingSeen.insert(id)
            if item.slot.isWearable { data.equipped[item.slot.rawValue] = id }
        }
    }
    #endif

    func markSewingSeen() {
        if !waitingInBox.isEmpty { waitingInBox = SewingUpdate() }
        guard !data.sewing.isSubset(of: data.sewingSeen) else { return }
        data.sewingSeen.formUnion(data.sewing)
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

    /// Free needle boxes a No Ads owner has left on the given day.
    func freeBoxesLeft(today: String = PackStore.dayKey(Date())) -> Int {
        guard data.freeBoxDay == today else { return ProgressData.freeBoxesPerDay }
        return max(0, ProgressData.freeBoxesPerDay - data.freeBoxes)
    }

    /// No Ads owners: a fresh needle box without an ad, up to three a day.
    /// False when today's free boxes are used up.
    @discardableResult
    func openFreeBox(today: String = PackStore.dayKey(Date())) -> Bool {
        guard freeBoxesLeft(today: today) > 0 else { return false }
        if data.freeBoxDay != today {
            data.freeBoxDay = today
            data.freeBoxes = 0
        }
        data.freeBoxes += 1
        data.needles += ProgressData.needlesPerBox
        save()
        return true
    }

    func isFlawless(_ level: Int) -> Bool {
        data.flawless.contains(level)
    }

    /// A bought needle pack. False when this transaction was already delivered.
    @discardableResult
    func addPurchasedNeedles(_ count: Int, transaction id: String) -> Bool {
        guard !data.deliveredPurchases.contains(id) else { return false }
        data.deliveredPurchases.insert(id)
        data.needles += max(0, count)
        save()
        return true
    }

    func markTangleTipSeen() {
        guard !data.seenTangleTip else { return }
        data.seenTangleTip = true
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
    /// Days stitched late from the album don't count.
    func streak(today: Date = Date(), calendar: Calendar = PackStore.dailyCalendar) -> Int {
        func onTime(_ day: Date) -> Bool {
            guard let result = data.daily[PackStore.dayKey(day, calendar: calendar)] else { return false }
            return !result.isLate
        }
        var day = calendar.startOfDay(for: today)
        if !onTime(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var count = 0
        while onTime(day) {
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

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
    /// Nine's pincushion (1.3): ids of earned pins, and those already seen.
    var badges: Set<String> = []
    var badgesSeen: Set<String> = []
    /// Taps on the napping Düğüm and replays of a patch's tune (for two secret pins).
    var kittenPets: Int = 0
    var tunePlays: Int = 0
    /// The weekly leaderboard's week (its Monday's day key) and first-time solves in it.
    var weekKey: String = ""
    var weekLevels: Int = 0
    /// 1.5 gold thread: current length, longest ever, and whether its first card was shown.
    var goldThread: Int = 0
    var goldThreadBest: Int = 0
    var seenGoldThreadTip: Bool = false
    /// 1.5 teyels: how many the player holds, the missed days they covered, and how many
    /// were due so far (one per 5 on-time daily patches). -1: not set yet (older file).
    var teyels: Int = 0
    var teyelDays: Set<String> = []
    var teyelsGranted: Int = 0
    /// 1.5: the one-time card before the first hard patch.
    var seenHardIntro: Bool = false
    /// 1.5.1: the one-time card at the first needle that costs a gold stitch.
    var seenNeedleTip: Bool = false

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
        badges = try c.decodeIfPresent(Set<String>.self, forKey: .badges) ?? []
        badgesSeen = try c.decodeIfPresent(Set<String>.self, forKey: .badgesSeen) ?? []
        kittenPets = try c.decodeIfPresent(Int.self, forKey: .kittenPets) ?? 0
        tunePlays = try c.decodeIfPresent(Int.self, forKey: .tunePlays) ?? 0
        weekKey = try c.decodeIfPresent(String.self, forKey: .weekKey) ?? ""
        weekLevels = try c.decodeIfPresent(Int.self, forKey: .weekLevels) ?? 0
        goldThread = try c.decodeIfPresent(Int.self, forKey: .goldThread) ?? 0
        goldThreadBest = try c.decodeIfPresent(Int.self, forKey: .goldThreadBest) ?? 0
        seenGoldThreadTip = try c.decodeIfPresent(Bool.self, forKey: .seenGoldThreadTip) ?? false
        teyels = try c.decodeIfPresent(Int.self, forKey: .teyels) ?? 0
        teyelDays = try c.decodeIfPresent(Set<String>.self, forKey: .teyelDays) ?? []
        // A file from before 1.5 starts counting from now: no teyels for old dailies.
        teyelsGranted = try c.decodeIfPresent(Int.self, forKey: .teyelsGranted) ?? -1
        seenHardIntro = try c.decodeIfPresent(Bool.self, forKey: .seenHardIntro) ?? false
        seenNeedleTip = try c.decodeIfPresent(Bool.self, forKey: .seenNeedleTip) ?? false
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
    /// Pins earned while playing, shown one by one as a small note at the top (1.3).
    @Published var newBadges: [Badge] = []
    /// Teyels the last daily patch added, for the daily card (1.5).
    @Published var newTeyels = 0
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
        if data.teyelsGranted < 0 { data.teyelsGranted = onTimeDailies / Teyel.perDailies }
        // Players coming from 1.0/1.1 get what their progress already earned.
        // Shown as one "waiting in the box" note, not as a card per item.
        // Pins their progress already earned wait in the pincushion with a "new" dot.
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
        if firstTime {
            data.level = number + 1
            countWeekLevel()
        }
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
        newTeyels = late ? 0 : grantTeyels()
        save()
        refreshSewing()
    }

    // MARK: Gold thread and teyels (1.5)

    /// A first solve from level 10 on lengthens the thread (all spools kept) or cuts it.
    /// Finished with help (1.5.1), it holds where it is, or snaps when `assistBreaks` is on.
    /// Replays, the daily patch and the tutorial chapter leave it alone (nil).
    @discardableResult
    func recordGoldThread(level: Int, flawless: Bool, assisted: Bool = false, firstTime: Bool,
                          paysNeedles: Bool, assistBreaks: Bool = false) -> GoldThreadStep? {
        guard firstTime, level >= GoldThread.startLevel else { return nil }
        let before = data.goldThread
        var held = false
        let after: Int
        if !flawless {
            after = 0
        } else if assisted {
            held = !assistBreaks
            after = assistBreaks ? 0 : before
        } else {
            after = before + 1
        }
        let needles = after > before && paysNeedles ? GoldThread.needles(at: after) : 0
        data.goldThread = after
        data.goldThreadBest = max(data.goldThreadBest, after)
        data.needles += needles
        save()
        return GoldThreadStep(before: before, after: after, needles: needles, held: held)
    }

    /// The one-time card at the first needle that costs a gold stitch (1.5.1).
    func markNeedleTipSeen() {
        guard !data.seenNeedleTip else { return }
        data.seenNeedleTip = true
        save()
    }

    func markGoldThreadTipSeen() {
        guard !data.seenGoldThreadTip else { return }
        data.seenGoldThreadTip = true
        save()
    }

    func markHardIntroSeen() {
        guard !data.seenHardIntro else { return }
        data.seenHardIntro = true
        save()
    }

    /// Daily patches finished on their own day.
    var onTimeDailies: Int { data.daily.values.filter { !$0.isLate }.count }

    /// One teyel per 5 on-time daily patches, kept up to the cap. Returns how many were added.
    @discardableResult
    func grantTeyels() -> Int {
        let due = onTimeDailies / Teyel.perDailies
        var added = 0
        while data.teyelsGranted < due {
            data.teyelsGranted += 1
            if data.teyels < Teyel.cap {
                data.teyels += 1
                added += 1
            }
        }
        return added
    }

    /// Covers the missed days just before today with teyels, when there are enough of them
    /// and a streak runs on behind the gap. Returns how many were used.
    @discardableResult
    func mendStreak(today: Date = Date(), calendar: Calendar = PackStore.dailyCalendar) -> Int {
        guard data.teyels > 0, let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: today)) else {
            return 0
        }
        var missed: [String] = []
        var day = yesterday
        while !counts(day, calendar: calendar) {
            missed.append(PackStore.dayKey(day, calendar: calendar))
            guard missed.count <= data.teyels,
                  let previous = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = previous
        }
        guard !missed.isEmpty else { return 0 }
        data.teyelDays.formUnion(missed)
        data.teyels -= missed.count
        save()
        return missed.count
    }

    /// A day that keeps the streak going: stitched on time, or held by a teyel.
    private func counts(_ day: Date, calendar: Calendar) -> Bool {
        let key = PackStore.dayKey(day, calendar: calendar)
        if data.teyelDays.contains(key) { return true }
        guard let result = data.daily[key] else { return false }
        return !result.isLate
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
        // Pins first: finding every secret pin earns a sewing box piece.
        refreshBadges(announce: announce)
        let earned = SewingBox.earned(by: SewingBox.stats(from: data))
        let fresh = earned.subtracting(data.sewing)
        var update = SewingUpdate()
        if !fresh.isEmpty {
            data.sewing.formUnion(fresh)
            // Starting items are never news.
            let starters = Set(SewingBox.all.filter { $0.rule == .start }.map(\.id))
            data.sewingSeen.formUnion(fresh.intersection(starters))
            update.items = SewingBox.everything.filter { fresh.contains($0.id) && !starters.contains($0.id) }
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
        // Dressing everyone up is a secret pin.
        refreshSewing()
    }

    /// Earned items not yet seen in the box.
    var unseenSewing: [SewingItem] {
        SewingBox.everything.filter { data.sewing.contains($0.id) && !data.sewingSeen.contains($0.id) }
    }

    // MARK: Pincushion (1.3)

    /// Adds every pin the totals now earn. With `announce`, new pins also queue a note.
    /// Returns the new pins.
    @discardableResult
    func refreshBadges(announce: Bool = true) -> [Badge] {
        let fresh = Badges.earned(by: Badges.stats(from: data)).subtracting(data.badges)
        guard !fresh.isEmpty else { return [] }
        let found = Badges.all.filter { fresh.contains($0.id) }
        data.badges.formUnion(fresh)
        save()
        badgesChanged(found, announce: announce)
        return found
    }

    /// A pin earned by a moment in play. False when it was already earned.
    @discardableResult
    func award(_ id: String) -> Bool {
        guard let badge = Badges.find(id), badge.rule == .event, !data.badges.contains(id) else { return false }
        data.badges.insert(id)
        save()
        badgesChanged([badge], announce: true)
        refreshSewing()
        return true
    }

    func hasBadge(_ id: String) -> Bool { data.badges.contains(id) }

    var unseenBadges: [Badge] {
        Badges.all.filter { data.badges.contains($0.id) && !data.badgesSeen.contains($0.id) }
    }

    func markBadgesSeen() {
        guard !data.badges.isSubset(of: data.badgesSeen) else { return }
        data.badgesSeen.formUnion(data.badges)
        save()
    }

    /// The player tapped the napping Düğüm.
    func petKitten() {
        data.kittenPets += 1
        save()
        if data.kittenPets <= Badges.kittenPetsNeeded { refreshSewing() }
    }

    /// The player replayed a finished patch's tune.
    func countTunePlay() {
        data.tunePlays += 1
        save()
        if data.tunePlays <= Badges.tunePlaysNeeded { refreshSewing() }
    }

    private func badgesChanged(_ found: [Badge], announce: Bool) {
        if announce { newBadges += found }
        NotificationCenter.default.post(name: .purlBadgesChanged, object: nil)
        let ids = found.map(\.id)
        Task { @MainActor in
            if announce {
                for id in ids { Track.badgeEarned(id) }
            } else {
                Track.badgesBackfilled(ids.count)
            }
        }
    }

    // MARK: Weekly leaderboard

    /// First-time solves this week (weeks start Monday 00:00 UTC, like the leaderboard).
    func weekLevels(now: Date = Date()) -> Int {
        data.weekKey == ProgressStore.weekKey(for: now) ? data.weekLevels : 0
    }

    private func countWeekLevel(now: Date = Date()) {
        let key = ProgressStore.weekKey(for: now)
        if data.weekKey != key {
            data.weekKey = key
            data.weekLevels = 0
        }
        data.weekLevels += 1
    }

    /// The day key of the Monday (UTC) that starts the week holding `date`.
    static func weekKey(for date: Date) -> String {
        var calendar = PackStore.dailyCalendar
        calendar.firstWeekday = 2
        let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
        return PackStore.dayKey(start, calendar: calendar)
    }

    #if DEBUG
    /// Screenshots only: owns the given pins (seen, so no dot), then whatever they unlock.
    func debugPins(_ ids: [String]) {
        let valid = ids.filter { Badges.find($0) != nil }
        data.badges.formUnion(valid)
        data.badgesSeen.formUnion(valid)
        refreshSewing(announce: false)
    }

    /// Screenshots only: owns and wears the given items.
    /// CI: the daily done card right after a tack was earned (1.5).
    func debugNewTack() {
        data.teyels = max(data.teyels, 1)
        newTeyels = 1
    }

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
        // A teyel day keeps the streak going without adding to it (1.5).
        var count = 0
        while onTime(day) || data.teyelDays.contains(PackStore.dayKey(day, calendar: calendar)) {
            if onTime(day) { count += 1 }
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

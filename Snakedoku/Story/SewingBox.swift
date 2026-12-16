import SwiftUI

/// Nine's sewing box (1.2): 28 collectibles earned by playing (plus 1.3's detective cap from the pincushion). No money, no chance:
/// every item has one fixed condition, checked by a pure function over the player's
/// progress, so the same progress always gives the same box.
enum SewingSlot: String, CaseIterable, Codable {
    case needle, buttons, thimble, kitten

    /// Slots with one item worn at a time. Thimbles sit on a shelf together.
    var isWearable: Bool { self != .thimble }
}

/// What the player has done: the only input the rules read.
struct SewingStats: Equatable {
    var chaptersDone = 0
    var levelsDone = 0
    var noNeedleSolves = 0
    var tangles = 0
    var dailyCount = 0
    var bestStreak = 0
    var bestMonth = 0
    var fullMonth = false
    /// Secret pins found (1.3).
    var secretPins = 0
}

enum SewingRule: Hashable {
    case start
    case chapter(Int)
    case levels(Int)
    case noNeedle(Int)
    case streak(Int)
    case dailies(Int)
    case dailiesInMonth(Int)
    case fullMonth
    case firstTangle
    /// Every secret pin in Nine's pincushion (1.3).
    case secretPins(Int)

    func isMet(by s: SewingStats) -> Bool {
        guard let (have, need) = progress(s) else { return true }
        return have >= need
    }

    /// (have, need) for the locked-item counter, nil for .start.
    func progress(_ s: SewingStats) -> (Int, Int)? {
        switch self {
        case .start: return nil
        case .chapter(let n): return (min(s.chaptersDone, n), n)
        case .levels(let n): return (min(s.levelsDone, n), n)
        case .noNeedle(let n): return (min(s.noNeedleSolves, n), n)
        case .streak(let n): return (min(s.bestStreak, n), n)
        case .dailies(let n): return (min(s.dailyCount, n), n)
        case .dailiesInMonth(let n): return (min(s.bestMonth, n), n)
        case .fullMonth: return (s.fullMonth ? 1 : 0, 1)
        case .firstTangle: return (min(s.tangles, 1), 1)
        case .secretPins(let n): return (min(s.secretPins, n), n)
        }
    }
}

struct SewingItem: Identifiable, Hashable {
    let id: String
    let slot: SewingSlot
    /// English key; `displayName` is in the interface language.
    let name: String
    let rule: SewingRule
    let mainHex: UInt32
    let accentHex: UInt32

    var displayName: String { name.localized }
    var main: Color { Color(hex: mainHex) }
    var accent: Color { Color(hex: accentHex) }

    /// Light fills take the dark button ink; dark ones take white.
    var isLight: Bool {
        let r = Double((mainHex >> 16) & 0xFF), g = Double((mainHex >> 8) & 0xFF), b = Double(mainHex & 0xFF)
        return (0.299 * r + 0.587 * g + 0.114 * b) / 255 > 0.55
    }
}

enum SewingBox {
    static let needlesPerSet = 5

    static let all: [SewingItem] = [
        // Needles: mastery and streaks. Worn on Purl's head.
        SewingItem(id: "needle.steel", slot: .needle, name: "Steel needle", rule: .start, mainHex: 0x9AA3AD, accentHex: 0x6B737C),
        SewingItem(id: "needle.brass", slot: .needle, name: "Brass needle", rule: .noNeedle(10), mainHex: 0xC9A227, accentHex: 0x8E6F12),
        SewingItem(id: "needle.redbead", slot: .needle, name: "Red bead needle", rule: .streak(7), mainHex: 0xB0B7BE, accentHex: 0xC0392B),
        SewingItem(id: "needle.net", slot: .needle, name: "Grandpa's net needle", rule: .chapter(3), mainHex: 0xB98B5E, accentHex: 0x7A5634),
        SewingItem(id: "needle.snowflake", slot: .needle, name: "Snowflake needle", rule: .chapter(4), mainHex: 0xE6EEF5, accentHex: 0x8FA9C9),
        SewingItem(id: "needle.silver", slot: .needle, name: "Silver needle", rule: .noNeedle(50), mainHex: 0xD9DEE3, accentHex: 0x9BA4AD),
        SewingItem(id: "needle.moon", slot: .needle, name: "Moon needle", rule: .streak(30), mainHex: 0x2E3A66, accentHex: 0xF2D27A),
        // Button sets: one per story chapter. Shown on the board; numbers stay readable.
        SewingItem(id: "buttons.mustard", slot: .buttons, name: "Mustard", rule: .start, mainHex: 0xD9A441, accentHex: 0xA87A22),
        SewingItem(id: "buttons.wood", slot: .buttons, name: "Wood", rule: .chapter(1), mainHex: 0xC79A6B, accentHex: 0x8C6239),
        SewingItem(id: "buttons.shell", slot: .buttons, name: "Seashell", rule: .chapter(2), mainHex: 0xF0DCC8, accentHex: 0xC29A7A),
        SewingItem(id: "buttons.buoy", slot: .buttons, name: "Buoy", rule: .chapter(3), mainHex: 0xE06A55, accentHex: 0xA8402F),
        SewingItem(id: "buttons.snow", slot: .buttons, name: "Snow", rule: .chapter(4), mainHex: 0xE9F0F7, accentHex: 0x8FA9C9),
        SewingItem(id: "buttons.cookie", slot: .buttons, name: "Cookie", rule: .chapter(5), mainHex: 0xD4A06A, accentHex: 0x9A6A3C),
        SewingItem(id: "buttons.pearl", slot: .buttons, name: "Pearl", rule: .chapter(6), mainHex: 0xF6F1EA, accentHex: 0xCFC4B5),
        SewingItem(id: "buttons.kraft", slot: .buttons, name: "Kraft card", rule: .chapter(7), mainHex: 0xC9A97F, accentHex: 0x8E7151),
        SewingItem(id: "buttons.stamp", slot: .buttons, name: "Postage stamp", rule: .chapter(8), mainHex: 0xA8CBB8, accentHex: 0x4F7F6B),
        SewingItem(id: "buttons.pastel", slot: .buttons, name: "Pastel", rule: .chapter(9), mainHex: 0xF2C9CF, accentHex: 0xB59ACB),
        SewingItem(id: "buttons.gold", slot: .buttons, name: "Gold rim", rule: .chapter(10), mainHex: 0xF3E6C4, accentHex: 0xC9A227),
        // Thimbles: the daily patch. All on a shelf beside the month quilt.
        SewingItem(id: "thimble.cotton", slot: .thimble, name: "Cotton thimble", rule: .dailies(1), mainHex: 0xF4EFE6, accentHex: 0xC8BBA6),
        SewingItem(id: "thimble.copper", slot: .thimble, name: "Copper thimble", rule: .streak(3), mainHex: 0xC07A4F, accentHex: 0x8A5232),
        SewingItem(id: "thimble.porcelain", slot: .thimble, name: "Porcelain thimble", rule: .streak(14), mainHex: 0xF7F7F4, accentHex: 0x4F6FA8),
        SewingItem(id: "thimble.flower", slot: .thimble, name: "Flowered thimble", rule: .dailiesInMonth(15), mainHex: 0xF3DCE0, accentHex: 0xC46A7E),
        SewingItem(id: "thimble.month", slot: .thimble, name: "Month thimble", rule: .fullMonth, mainHex: 0xE8C76A, accentHex: 0xA8862C),
        // Düğüm's accessories: total levels. Seen on the tangle and chapter screens.
        SewingItem(id: "kitten.ribbon", slot: .kitten, name: "Red ribbon", rule: .firstTangle, mainHex: 0xC0392B, accentHex: 0x8E2A1F),
        SewingItem(id: "kitten.bell", slot: .kitten, name: "Little bell", rule: .dailies(10), mainHex: 0xE0B84C, accentHex: 0xA8862C),
        SewingItem(id: "kitten.scarf", slot: .kitten, name: "Scarf", rule: .levels(100), mainHex: 0x5B7DB1, accentHex: 0xE9F0F7),
        SewingItem(id: "kitten.bowtie", slot: .kitten, name: "Bow tie", rule: .levels(250), mainHex: 0x3D405B, accentHex: 0x6E7194),
        SewingItem(id: "kitten.crown", slot: .kitten, name: "Knitted crown", rule: .levels(500), mainHex: 0xD9A441, accentHex: 0xC8553D),
    ]

    /// The pincushion's reward (1.3): outside the 28, so the box's sets and Nine's signature
    /// stay as they were; shown in Düğüm's row.
    static let detectiveCap = SewingItem(id: "kitten.cap", slot: .kitten, name: "Detective cap",
                                         rule: .secretPins(Badges.secretCount), mainHex: 0xA67C52, accentHex: 0x5E4630)

    /// The 28 pieces plus the pincushion's reward.
    static let everything: [SewingItem] = all + [detectiveCap]

    static func find(_ id: String) -> SewingItem? { everything.first { $0.id == id } }

    /// The 28 pieces of a slot (sets and their bonus are counted on these).
    static func items(in slot: SewingSlot) -> [SewingItem] { all.filter { $0.slot == slot } }

    /// What the box shows in a slot's row.
    static func shown(in slot: SewingSlot) -> [SewingItem] { everything.filter { $0.slot == slot } }

    /// The item worn when nothing is chosen; the kitten wears nothing by default.
    static func defaultItem(for slot: SewingSlot) -> SewingItem? {
        items(in: slot).first { $0.rule == .start }
    }

    /// Every item whose condition the stats meet.
    static func earned(by stats: SewingStats) -> Set<String> {
        Set(everything.filter { $0.rule.isMet(by: stats) }.map(\.id))
    }

    /// Slots whose every item is owned.
    static func completeSlots(owned: Set<String>) -> Set<SewingSlot> {
        Set(SewingSlot.allCases.filter { slot in items(in: slot).allSatisfy { owned.contains($0.id) } })
    }

    // MARK: Stats from progress

    static func stats(from data: ProgressData, calendar: Calendar = PackStore.dailyCalendar) -> SewingStats {
        let days = Set(data.daily.keys.compactMap { PackStore.date(fromKey: $0, calendar: calendar) }
            .map { calendar.startOfDay(for: $0) })
        // Missed days stitched later fill month quilts but never a streak (1.3).
        let onTimeDays = Set(data.daily.filter { !$0.value.isLate }.keys
            .compactMap { PackStore.date(fromKey: $0, calendar: calendar) }
            .map { calendar.startOfDay(for: $0) })
        let months = monthCounts(days, calendar: calendar)
        let levelsDone = max(0, data.level - 1)
        return SewingStats(
            chaptersDone: levelsDone / Chapter.size,
            levelsDone: levelsDone,
            noNeedleSolves: data.noNeedleSolves,
            tangles: data.tangles,
            dailyCount: days.count,
            bestStreak: longestRun(onTimeDays, bridges: Set(data.teyelDays.compactMap { PackStore.date(fromKey: $0, calendar: calendar) }
                .map { calendar.startOfDay(for: $0) }), calendar: calendar),
            bestMonth: months.values.max() ?? 0,
            fullMonth: months.contains { month, count in
                calendar.range(of: .day, in: .month, for: month)?.count == count
            },
            secretPins: Badges.secretsFound(in: data.badges)
        )
    }

    /// Longest run of consecutive days. `bridges` (teyel days, 1.5) keep a run going
    /// without adding to its length.
    static func longestRun(_ days: Set<Date>, bridges: Set<Date> = [], calendar: Calendar) -> Int {
        let all = days.union(bridges)
        var best = 0
        for day in all {
            guard let before = calendar.date(byAdding: .day, value: -1, to: day), !all.contains(before) else { continue }
            var length = days.contains(day) ? 1 : 0
            var next = day
            while let following = calendar.date(byAdding: .day, value: 1, to: next), all.contains(following) {
                if days.contains(following) { length += 1 }
                next = following
            }
            best = max(best, length)
        }
        return best
    }

    /// Days per calendar month, keyed by the month's first day.
    static func monthCounts(_ days: Set<Date>, calendar: Calendar) -> [Date: Int] {
        var counts: [Date: Int] = [:]
        for day in days {
            guard let month = calendar.dateInterval(of: .month, for: day)?.start else { continue }
            counts[month, default: 0] += 1
        }
        return counts
    }
}

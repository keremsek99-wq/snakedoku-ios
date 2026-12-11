import SwiftUI

/// Nine's pincushion (1.3): 26 pins for things done while playing, 12 of them secret.
/// Pins never cost or pay anything; finding every secret pin gives Düğüm a detective cap.
/// Each pin is mirrored to a Game Center achievement with the same id.

/// How a pin's head is cut.
enum PinHead: Hashable {
    case round, flower, star, heart
}

/// An ellipse in a glyph's 40 x 40 box (the path parser has no arcs).
struct PinDot: Hashable {
    var x: CGFloat, y: CGFloat, rx: CGFloat, ry: CGFloat
    var filled = true
}

/// What is drawn on a pin's head: a short text, or paths and dots in a 40 x 40 box.
struct PinGlyph: Hashable {
    var text: String? = nil
    var fill: String? = nil
    var stroke: String? = nil
    var dots: [PinDot] = []
    var lineWidth: CGFloat = 3

    static func text(_ s: String) -> PinGlyph { PinGlyph(text: s) }
}

enum BadgeRule: Hashable {
    case levels(Int)
    case chapters(Int)
    case gold(Int)
    case goldQuilt
    case noNeedle(Int)
    case streak(Int)
    case fullMonth
    case quickDaily
    case lateDaily
    case sundayBest
    case kittenPets(Int)
    case tunePlays(Int)
    /// Earned by a moment in play (`ProgressStore.award`), not by totals.
    case event

    /// (have, need) for totals; nil for events.
    func progress(_ s: BadgeStats) -> (have: Int, need: Int)? {
        switch self {
        case .levels(let n): return (min(s.levelsDone, n), n)
        case .chapters(let n): return (min(s.chaptersDone, n), n)
        case .gold(let n): return (min(s.goldStitches, n), n)
        case .goldQuilt: return (s.goldQuilt ? 1 : 0, 1)
        case .noNeedle(let n): return (min(s.noNeedleSolves, n), n)
        case .streak(let n): return (min(s.bestStreak, n), n)
        case .fullMonth: return (s.fullMonth ? 1 : 0, 1)
        case .quickDaily: return (s.quickDaily ? 1 : 0, 1)
        case .lateDaily: return (min(s.lateDays, 1), 1)
        case .sundayBest: return (s.sundayBest ? 1 : 0, 1)
        case .kittenPets(let n): return (min(s.kittenPets, n), n)
        case .tunePlays(let n): return (min(s.tunePlays, n), n)
        case .event: return nil
        }
    }

    func isMet(by s: BadgeStats) -> Bool {
        guard let (have, need) = progress(s) else { return false }
        return have >= need
    }
}

/// Everything the total-based pins read.
struct BadgeStats: Equatable {
    var levelsDone = 0
    var chaptersDone = 0
    var goldStitches = 0
    var goldQuilt = false
    var noNeedleSolves = 0
    var bestStreak = 0
    var fullMonth = false
    var quickDaily = false
    var lateDays = 0
    var sundayBest = false
    var kittenPets = 0
    var tunePlays = 0
}

struct Badge: Identifiable, Hashable {
    let id: String
    /// English keys; the display versions are in the interface language.
    let title: String
    /// What it takes (shown for open pins and for secret pins once found).
    let detail: String
    /// Secret pins: a riddle shown while the pin is still wrapped.
    let hint: String?
    let rule: BadgeRule
    /// Game Center points (100 at most each, 1,000 at most in all).
    let points: Int
    let head: PinHead
    let hex: UInt32
    let glyph: PinGlyph

    var isSecret: Bool { hint != nil }
    var displayTitle: String { title.localized }
    var displayDetail: String { detail.localized }
    var displayHint: String { (hint ?? detail).localized }
    var color: Color { Color(hex: hex) }
    var gameCenterID: String { "com.keremsekerci.snakedoku.badge.\(id)" }

    /// Light heads take the dark ink.
    var isLight: Bool {
        let r = Double((hex >> 16) & 0xFF), g = Double((hex >> 8) & 0xFF), b = Double(hex & 0xFF)
        return (0.299 * r + 0.587 * g + 0.114 * b) / 255 > 0.6
    }
}

enum Badges {
    // Pins earned by a moment in play.
    static let nightOwl = "night_owl"
    static let lastMinute = "last_minute"
    static let earlyBird = "early_bird"
    static let regret = "second_thoughts"
    static let lightning = "lightning"
    static let patience = "patience"
    static let lastHole = "last_hole"
    static let showOff = "show_off"

    /// Thresholds the moments are checked against.
    static let undoHoles = 30
    static let lightningSeconds = 15
    static let lightningSide = 7
    static let patienceSeconds = 600
    static let nightHours = 2..<5
    static let dailyEdgeSeconds = 5 * 60
    static let kittenPetsNeeded = 10
    static let tunePlaysNeeded = 20

    private static let goldHex: UInt32 = 0xD9A441

    static let all: [Badge] = [
        // Open pins.
        Badge(id: "first_knot", title: "First knot", detail: "Finish your first level.", hint: nil,
              rule: .levels(1), points: 5, head: .round, hex: 0xC8553D, glyph: .text("1")),
        Badge(id: "first_quilt", title: "First quilt", detail: "Finish chapter 1.", hint: nil,
              rule: .chapters(1), points: 10, head: .flower, hex: 0xC79A6B, glyph: .text("1")),
        Badge(id: "three_quilts", title: "Three quilts", detail: "Finish 3 chapters.", hint: nil,
              rule: .chapters(3), points: 20, head: .flower, hex: 0xE06A55, glyph: .text("3")),
        Badge(id: "ten_quilts", title: "Ten quilts", detail: "Finish 10 chapters.", hint: nil,
              rule: .chapters(10), points: 50, head: .flower, hex: 0x4F7F6B, glyph: .text("10")),
        Badge(id: "levels_100", title: "100 patches", detail: "Stitch 100 levels.", hint: nil,
              rule: .levels(100), points: 20, head: .round, hex: 0x5B7DB1, glyph: .text("100")),
        Badge(id: "levels_500", title: "500 patches", detail: "Stitch 500 levels.", hint: nil,
              rule: .levels(500), points: 50, head: .round, hex: 0x3D405B, glyph: .text("500")),
        Badge(id: "levels_1000", title: "A thousand patches", detail: "Stitch all 1,000 levels.", hint: nil,
              rule: .levels(1000), points: 100, head: .star, hex: 0x2E3A66, glyph: .text("1000")),
        Badge(id: "first_gold", title: "First gold stitch", detail: "Finish a level with all 3 spools.", hint: nil,
              rule: .gold(1), points: 5, head: .round, hex: goldHex,
              glyph: PinGlyph(fill: "M20 5l4.4 9 9.9 1.4-7.2 7 1.7 9.8L20 27.6l-8.8 4.6 1.7-9.8-7.2-7 9.9-1.4z")),
        Badge(id: "gold_quilt", title: "Golden quilt", detail: "Gold stitches on all 24 patches of a chapter.", hint: nil,
              rule: .goldQuilt, points: 50, head: .flower, hex: goldHex, glyph: .text("24")),
        Badge(id: "steady_hand", title: "Steady hand", detail: "100 levels without a needle.", hint: nil,
              rule: .noNeedle(100), points: 30, head: .round, hex: 0x9AA3AD,
              glyph: PinGlyph(stroke: "M9 31L27 13", dots: [PinDot(x: 29.5, y: 10.5, rx: 3.2, ry: 3.2, filled: false)], lineWidth: 3.2)),
        Badge(id: "streak_7", title: "One week", detail: "A 7-day daily streak.", hint: nil,
              rule: .streak(7), points: 20, head: .star, hex: 0xC0392B, glyph: .text("7")),
        Badge(id: "streak_30", title: "One month", detail: "A 30-day daily streak.", hint: nil,
              rule: .streak(30), points: 60, head: .star, hex: 0x8E2A1F, glyph: .text("30")),
        Badge(id: "month_quilt", title: "Month quilt", detail: "Stitch every daily patch of a month.", hint: nil,
              rule: .fullMonth, points: 50, head: .flower, hex: 0xB59ACB, glyph: .text("31")),
        Badge(id: "quick_fingers", title: "Quick fingers", detail: "Finish a daily patch in under a minute without a needle.", hint: nil,
              rule: .quickDaily, points: 25, head: .round, hex: 0x7FA57A,
              glyph: PinGlyph(stroke: "M20 22v-7M16 5h8M20 5v5", dots: [PinDot(x: 20, y: 22, rx: 12, ry: 12, filled: false)], lineWidth: 3)),

        // Secret pins.
        Badge(id: "late_stitch", title: "Better late than never", detail: "Stitch a missed day from the album.",
              hint: "Some days wait in the album.",
              rule: .lateDaily, points: 10, head: .round, hex: 0xC46A7E,
              glyph: PinGlyph(stroke: "M8 11h24v21H8zM8 17h24M14 7v7M26 7v7", lineWidth: 2.8)),
        Badge(id: nightOwl, title: "Night owl", detail: "Finish a level between 2 and 5 at night.",
              hint: "Stitch while the city sleeps.",
              rule: .event, points: 15, head: .round, hex: 0x2E3A66,
              glyph: PinGlyph(fill: "M26 5C16 6 8 13 8 21s7 15 18 15c-7-3-11-9-11-15s4-12 11-16z")),
        Badge(id: lastMinute, title: "Just in time", detail: "Finish the daily patch in its last 5 minutes.",
              hint: "Beat the clock to tomorrow.",
              rule: .event, points: 20, head: .round, hex: 0xA8402F,
              glyph: PinGlyph(stroke: "M11 6h18M11 34h18M13 6c0 9 14 9 14 14s-14 5-14 14M27 6c0 9-14 9-14 14s14 5 14 14", lineWidth: 2.8)),
        Badge(id: earlyBird, title: "Early bird", detail: "Finish a new daily patch in its first 5 minutes.",
              hint: "Be first at the new patch.",
              rule: .event, points: 20, head: .round, hex: 0xE8C76A,
              glyph: PinGlyph(stroke: "M20 4v5M20 31v5M4 20h5M31 20h5M8.7 8.7l3.5 3.5M27.8 27.8l3.5 3.5M8.7 31.3l3.5-3.5M27.8 12.2l3.5-3.5",
                              dots: [PinDot(x: 20, y: 20, rx: 7, ry: 7)], lineWidth: 2.8)),
        Badge(id: "cat_nap", title: "Let sleeping cats lie", detail: "Wake Düğüm 10 times.",
              hint: "Düğüm is napping. Or is he?",
              rule: .kittenPets(kittenPetsNeeded), points: 10, head: .heart, hex: 0xE0A15E, glyph: .text("z z")),
        Badge(id: "by_ear", title: "By ear", detail: "Replay patch tunes 20 times.",
              hint: "Some tunes are worth hearing again.",
              rule: .tunePlays(tunePlaysNeeded), points: 10, head: .round, hex: 0x5B7DB1,
              glyph: PinGlyph(stroke: "M17.5 28V8l11 4", dots: [PinDot(x: 13, y: 29, rx: 5.5, ry: 4.5)], lineWidth: 3)),
        Badge(id: regret, title: "Second thoughts", detail: "Take back 30 holes with Undo in one level.",
              hint: "Take it back. And back. And back.",
              rule: .event, points: 10, head: .round, hex: 0x8C6239,
              glyph: PinGlyph(stroke: "M14 9l-7 7 7 7M7 16h16c5 0 8 4 8 8s-3 8-8 8h-6", lineWidth: 3.2)),
        Badge(id: lightning, title: "Lightning", detail: "Finish a 7×7 or bigger board in 15 seconds, no needle.",
              hint: "A big board, a quick hand, no needle.",
              rule: .event, points: 40, head: .star, hex: 0xD9A441,
              glyph: PinGlyph(fill: "M23 3L9 23h9l-3 14 16-21h-9l3-13z")),
        Badge(id: patience, title: "Patient as a stone", detail: "Spend 10 minutes on a level and finish it without a needle.",
              hint: "Slow stitches count too.",
              rule: .event, points: 25, head: .round, hex: 0x8A8F96,
              glyph: PinGlyph(fill: "M7 27c0-9 6-16 14-16s12 6 12 13-5 9-13 9-13-1-13-6z")),
        Badge(id: lastHole, title: "One hole short", detail: "Get tangled at the last hole, then finish the level.",
              hint: "So close it hurts. Finish anyway.",
              rule: .event, points: 20, head: .round, hex: 0x6E7194,
              glyph: PinGlyph(dots: [PinDot(x: 20, y: 20, rx: 12, ry: 12, filled: false),
                                     PinDot(x: 20, y: 20, rx: 3.5, ry: 3.5)], lineWidth: 3)),
        Badge(id: showOff, title: "Show-off", detail: "Share a patch.",
              hint: "Let someone else see your work.",
              rule: .event, points: 10, head: .round, hex: 0x4F6FA8,
              glyph: PinGlyph(stroke: "M20 6v18M13 13l7-7 7 7M10 20v12h20V20", lineWidth: 3)),
        Badge(id: "sunday_best", title: "Sunday best", detail: "Wear an earned needle, button set and Düğüm piece at once.",
              hint: "Dress everyone up at once.",
              rule: .sundayBest, points: 15, head: .heart, hex: 0xC0392B,
              glyph: PinGlyph(fill: "M20 20L6 11v18zM20 20l14-9v18z", dots: [PinDot(x: 20, y: 20, rx: 4, ry: 4)])),
    ]

    static var secrets: [Badge] { all.filter(\.isSecret) }
    static var secretCount: Int { secrets.count }

    static func find(_ id: String) -> Badge? { all.first { $0.id == id } }

    /// Total-based pins the stats earn (moments are awarded as they happen).
    static func earned(by stats: BadgeStats) -> Set<String> {
        Set(all.filter { $0.rule.isMet(by: stats) }.map(\.id))
    }

    static func secretsFound(in owned: Set<String>) -> Int {
        secrets.filter { owned.contains($0.id) }.count
    }

    static func stats(from data: ProgressData, calendar: Calendar = PackStore.dailyCalendar) -> BadgeStats {
        let sewing = SewingBox.stats(from: data, calendar: calendar)
        var perChapter: [Int: Int] = [:]
        for level in data.flawless { perChapter[Chapter(level: level).number, default: 0] += 1 }
        let quick = data.daily.values.contains { !$0.isLate && $0.hints == 0 && $0.seconds < 60 }
        return BadgeStats(
            levelsDone: sewing.levelsDone,
            chaptersDone: sewing.chaptersDone,
            goldStitches: data.flawless.count,
            goldQuilt: perChapter.values.contains { $0 >= Chapter.size },
            noNeedleSolves: sewing.noNeedleSolves,
            bestStreak: sewing.bestStreak,
            fullMonth: sewing.fullMonth,
            quickDaily: quick,
            lateDays: data.daily.values.filter(\.isLate).count,
            sundayBest: sundayBest(data),
            kittenPets: data.kittenPets,
            tunePlays: data.tunePlays
        )
    }

    /// An earned (not starting) needle and button set, and any kitten piece, worn together.
    static func sundayBest(_ data: ProgressData) -> Bool {
        func earnedPiece(_ slot: SewingSlot) -> Bool {
            guard let id = data.equipped[slot.rawValue], let item = SewingBox.find(id) else { return false }
            return item.slot == slot && item.rule != .start && data.sewing.contains(id)
        }
        return earnedPiece(.needle) && earnedPiece(.buttons) && earnedPiece(.kitten)
    }

    /// Game Center progress, 0–100. Secret pins only report once found.
    static func percent(_ badge: Badge, owned: Bool, stats: BadgeStats) -> Double {
        if owned { return 100 }
        guard !badge.isSecret, let (have, need) = badge.rule.progress(stats), need > 1 else { return 0 }
        return min(99, Double(have) / Double(need) * 100)
    }

    // MARK: Moments

    /// The pins a finished board earns right now.
    /// `dailyKey`: the daily's day when it is today's daily finished on time.
    /// `firstTime`: the board was new to the player (a replayed board can't be lightning-fast).
    static func moments(rows: Int, cols: Int, seconds: Int, needles: Int, firstTime: Bool, tangledAtLastHole: Bool,
                        dailyKey: String?, now: Date = Date(), localCalendar: Calendar = .current,
                        dailyCalendar: Calendar = PackStore.dailyCalendar) -> [String] {
        var ids: [String] = []
        if nightHours.contains(localCalendar.component(.hour, from: now)) { ids.append(nightOwl) }
        if firstTime && rows >= lightningSide && cols >= lightningSide && needles == 0 && seconds <= lightningSeconds {
            ids.append(lightning)
        }
        if needles == 0 && seconds >= patienceSeconds { ids.append(patience) }
        if tangledAtLastHole { ids.append(lastHole) }
        if let key = dailyKey, key == PackStore.dayKey(now, calendar: dailyCalendar) {
            let since = now.timeIntervalSince(dailyCalendar.startOfDay(for: now))
            if since < Double(dailyEdgeSeconds) { ids.append(earlyBird) }
            if 86_400 - since <= Double(dailyEdgeSeconds) { ids.append(lastMinute) }
        }
        return ids
    }
}

import Foundation

/// 1.5: the gold thread ("altın iplik"). Each first solve from level 10 on that keeps all
/// three spools makes it one longer; a solve that lost a spool cuts it. It pays needles at
/// a few lengths. It is never shown below 3, so a new player never sees a zero.
enum GoldThread {
    /// Levels before this are the tutorial chapter: they neither lengthen nor cut the thread.
    static let startLevel = 10
    /// The thread shows on the home screen and the board from this length.
    static let showFrom = 3
    /// The first-time card that explains it, at this length.
    static let introAt = 2

    /// Needles the thread pays when it reaches `length`.
    static func needles(at length: Int) -> Int {
        switch length {
        case 3: return 1
        case 5: return 2
        case let n where n >= 10 && n % 10 == 0: return 3
        default: return 0
        }
    }

    /// The next length that pays, counting from `length`.
    static func nextReward(after length: Int) -> Int {
        if length < 3 { return 3 }
        if length < 5 { return 5 }
        return (length / 10 + 1) * 10
    }
}

/// What one finished level did to the gold thread.
struct GoldThreadStep: Equatable {
    var before: Int
    var after: Int
    /// Needles paid at this length (0 when it pays nothing or rewards are off).
    var needles: Int

    var grew: Bool { after > before }
    /// The thread was long enough to be on screen, and this solve cut it.
    var snapped: Bool { after == 0 && before >= GoldThread.showFrom }
}

/// 1.5: a teyel (basting stitch) holds the daily streak over one missed day.
/// One comes with every 5th daily patch finished on its day; a player holds at most 2.
enum Teyel {
    static let perDailies = 5
    static let cap = 2
}

/// Daily streak lengths that get their own line on the daily card.
enum StreakMilestone {
    static func isMilestone(_ streak: Int) -> Bool {
        streak == 7 || streak == 30 || (streak >= 100 && streak % 100 == 0)
    }
}

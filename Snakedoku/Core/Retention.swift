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

/// How a level was finished (1.5.1). One rule for the gold stitch, the gold thread and the
/// hard-patch needles: a patch finished with help (a needle, or a spool brought back with an
/// ad) earns none of them. Help never costs what you already have: the thread holds.
struct SolveGrade: Equatable {
    /// All spools at the end. A hard patch counts as kept whatever the spools.
    let keptSpools: Bool
    /// A needle was used, or a lost spool was brought back.
    let assisted: Bool

    init(spoolsLeft: Int, spoolsPerLevel: Int, isBoss: Bool, needlesUsed: Int, restoredSpool: Bool) {
        keptSpools = isBoss || spoolsLeft >= spoolsPerLevel
        assisted = needlesUsed > 0 || restoredSpool
    }

    /// The quilt's gold stitch, the gold stitches leaderboard and the thread's growth.
    var goldStitch: Bool { keptSpools && !assisted }

    /// Needles a first solve of a hard patch pays.
    func bossNeedles(_ kind: LevelKind) -> Int { assisted ? 0 : kind.bonusNeedles }
}

/// What one finished level did to the gold thread.
struct GoldThreadStep: Equatable {
    var before: Int
    var after: Int
    /// Needles paid at this length (0 when it pays nothing or rewards are off).
    var needles: Int
    /// Finished with help: the thread neither grew nor snapped (1.5.1).
    var held = false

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

/// What "Patch stitched" shows under the board (1.5.1): one sewing button per thing the
/// patch could earn. Sewn on when earned, an empty outline when not, so a player sees what
/// they got and what they missed in one look, without reading a sentence.
struct PatchToken: Equatable, Identifiable {
    enum Kind: Hashable { case goldStitch, goldThread, hardPatch, veryHardPatch }
    enum Status: Equatable { case earned, held, missed }
    /// Why a button stayed empty (or, for the thread, held or snapped).
    enum Reason: Equatable { case help, spools, snapped }

    let kind: Kind
    let status: Status
    var reason: Reason? = nil
    /// The gold thread's length: after it grew, or where it held or snapped.
    var length = 0
    /// Needles this button paid into the box.
    var needles = 0

    var id: Kind { kind }
}

enum PatchTokens {
    /// The buttons for a finished level, in the order they are sewn on. Daily patches have none.
    static func make(grade: SolveGrade, kind: LevelKind, firstSolve: Bool, step: GoldThreadStep?) -> [PatchToken] {
        var tokens: [PatchToken] = []
        if grade.goldStitch {
            tokens.append(PatchToken(kind: .goldStitch, status: .earned))
        } else {
            tokens.append(PatchToken(kind: .goldStitch, status: .missed, reason: grade.keptSpools ? .help : .spools))
        }
        if let step {
            if step.grew && step.after >= GoldThread.showFrom {
                tokens.append(PatchToken(kind: .goldThread, status: .earned, length: step.after, needles: step.needles))
            } else if step.held && step.before >= GoldThread.showFrom {
                tokens.append(PatchToken(kind: .goldThread, status: .held, reason: .help, length: step.before))
            } else if step.snapped {
                tokens.append(PatchToken(kind: .goldThread, status: .missed, reason: .snapped, length: step.before))
            }
        }
        if kind.isBoss && firstSolve {
            let boss: PatchToken.Kind = kind == .veryhard ? .veryHardPatch : .hardPatch
            let paid = grade.bossNeedles(kind)
            tokens.append(paid > 0 ? PatchToken(kind: boss, status: .earned, needles: paid)
                                   : PatchToken(kind: boss, status: .missed, reason: .help))
        }
        return tokens
    }
}

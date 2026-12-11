import GameKit
import UIKit

/// Game Center: sign-in, the leaderboards and the pins (as achievements).
///
/// Leaderboards (1.3 adds the last four):
/// - daily_time: today's patch, lowest time wins, resets every day at 00:00 UTC.
/// - level: the furthest level reached, all time.
/// - gold: gold-stitched levels, all time.
/// - weekly_levels: first-time solves this week, resets Mondays 00:00 UTC.
/// - speed_week: fastest 7×7 or bigger board without a needle, resets Mondays 00:00 UTC.
@MainActor
final class GameCenter: NSObject, ObservableObject, GKGameCenterControllerDelegate {
    static let shared = GameCenter()
    nonisolated static let dailyBoard = "com.keremsekerci.snakedoku.daily_time"
    nonisolated static let levelBoard = "com.keremsekerci.snakedoku.level"
    nonisolated static let goldBoard = "com.keremsekerci.snakedoku.gold"
    nonisolated static let weeklyBoard = "com.keremsekerci.snakedoku.weekly_levels"
    nonisolated static let speedBoard = "com.keremsekerci.snakedoku.speed_week"
    /// Boards larger than this (in both directions) count for the speed board.
    nonisolated static let speedSide = 7
    private static let reportedKey = "gcBadgePercent"
    private static let sentTotalsKey = "gcSentTotals"
    /// Each needle adds this many seconds to the leaderboard time.
    nonisolated static let needlePenalty = 30

    @Published private(set) var signedIn = false
    private var asked = false
    private weak var progress: ProgressStore?
    private var observer: NSObjectProtocol?

    /// Leaderboard value in seconds (format: elapsed time to the second).
    nonisolated static func leaderboardScore(seconds: Int, needles: Int) -> Int {
        max(1, seconds) + max(0, needles) * needlePenalty
    }

    func authenticate() {
        guard !asked else { return }
        #if DEBUG
        if UserDefaults.standard.string(forKey: "seedState") != nil { return }
        #endif
        asked = true
        GKLocalPlayer.local.authenticateHandler = { viewController, _ in
            Task { @MainActor in
                if let viewController, let top = Ads.topViewController() {
                    top.present(viewController, animated: true)
                }
                GameCenter.shared.signedIn = GKLocalPlayer.local.isAuthenticated
                if GKLocalPlayer.local.isAuthenticated { GameCenter.shared.catchUp() }
            }
        }
    }

    /// Keeps the progress so pins and all-time scores follow it.
    func attach(_ progress: ProgressStore) {
        self.progress = progress
        if observer == nil {
            observer = NotificationCenter.default.addObserver(forName: .purlBadgesChanged, object: nil, queue: .main) { _ in
                Task { @MainActor in GameCenter.shared.syncBadges() }
            }
        }
        catchUp()
    }

    /// Everything the player earned while signed out (or before 1.3) goes up once signed in.
    func catchUp() {
        syncBadges()
        submitTotals()
    }

    // MARK: Leaderboards

    /// After a finished board: the all-time totals, this week's count and, when it qualifies, the speed time.
    func levelFinished(rows: Int, cols: Int, seconds: Int, needles: Int, firstTime: Bool) {
        submitTotals()
        guard GKLocalPlayer.local.isAuthenticated, firstTime else { return }
        if rows >= GameCenter.speedSide && cols >= GameCenter.speedSide && needles == 0 {
            submit(max(1, seconds), to: [GameCenter.speedBoard])
        }
    }

    /// Level reached, gold stitches and this week's solves, each sent when it changed.
    func submitTotals() {
        guard GKLocalPlayer.local.isAuthenticated, let progress else { return }
        let totals: [String: Int] = [
            GameCenter.levelBoard: max(0, progress.data.level - 1),
            GameCenter.goldBoard: progress.data.flawless.count,
            GameCenter.weeklyBoard: progress.weekLevels(),
        ]
        var sent = UserDefaults.standard.dictionary(forKey: GameCenter.sentTotalsKey) as? [String: Int] ?? [:]
        // Weekly boards restart; a new week's first score always goes up.
        let week = ProgressStore.weekKey(for: Date())
        let sentKey: (String) -> String = { $0 == GameCenter.weeklyBoard ? "\($0)#\(week)" : $0 }
        for (board, value) in totals where value > 0 && sent[sentKey(board)] != value {
            submit(value, to: [board])
            sent[sentKey(board)] = value
        }
        sent = sent.filter { !$0.key.contains("#") || $0.key.hasSuffix(week) }
        UserDefaults.standard.set(sent, forKey: GameCenter.sentTotalsKey)
    }

    private func submit(_ score: Int, to boards: [String]) {
        GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local, leaderboardIDs: boards) { _ in }
    }

    // MARK: Pins as achievements

    /// Reports every pin whose progress went up since the last report. Game Center's own
    /// banner stays off: the game shows its own note.
    func syncBadges() {
        guard GKLocalPlayer.local.isAuthenticated, let progress else { return }
        let data = progress.data
        let stats = Badges.stats(from: data)
        let reported = UserDefaults.standard.dictionary(forKey: GameCenter.reportedKey) as? [String: Double] ?? [:]
        var batch: [GKAchievement] = []
        var next = reported
        for badge in Badges.all {
            let percent = Badges.percent(badge, owned: data.badges.contains(badge.id), stats: stats)
            let before = reported[badge.id] ?? 0
            guard percent >= 100 ? before < 100 : percent >= before + 1 else { continue }
            let achievement = GKAchievement(identifier: badge.gameCenterID)
            achievement.percentComplete = percent
            achievement.showsCompletionBanner = false
            batch.append(achievement)
            next[badge.id] = percent
        }
        guard !batch.isEmpty else { return }
        let toSave = next
        GKAchievement.report(batch) { error in
            // Unknown ids (not yet created in App Store Connect) fail: tried again next time.
            guard error == nil else { return }
            UserDefaults.standard.set(toSave, forKey: GameCenter.reportedKey)
        }
    }

    func showAchievements() {
        present(GKGameCenterViewController(state: .achievements))
    }

    func showLeaderboards() {
        present(GKGameCenterViewController(state: .leaderboards))
    }

    private func present(_ controller: GKGameCenterViewController) {
        if !GKLocalPlayer.local.isAuthenticated { authenticate() }
        guard let top = Ads.topViewController() else { return }
        controller.gameCenterDelegate = self
        top.present(controller, animated: true)
    }

    func submitDaily(seconds: Int, needles: Int) {
        guard GKLocalPlayer.local.isAuthenticated else { return }
        let score = GameCenter.leaderboardScore(seconds: seconds, needles: needles)
        GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local,
                                  leaderboardIDs: [GameCenter.dailyBoard]) { _ in }
    }

    func showDailyBoard() {
        if !GKLocalPlayer.local.isAuthenticated { authenticate() }
        guard let top = Ads.topViewController() else { return }
        let controller = GKGameCenterViewController(leaderboardID: GameCenter.dailyBoard,
                                                    playerScope: .global, timeScope: .today)
        controller.gameCenterDelegate = self
        top.present(controller, animated: true)
    }

    nonisolated func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        Task { @MainActor in
            gameCenterViewController.dismiss(animated: true)
        }
    }
}

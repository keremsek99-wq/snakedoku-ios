import GameKit
import UIKit

/// Game Center: sign-in and the daily time leaderboard (lowest time wins,
/// resets every day at 00:00 UTC, the same moment the daily patch changes).
@MainActor
final class GameCenter: NSObject, ObservableObject, GKGameCenterControllerDelegate {
    static let shared = GameCenter()
    nonisolated static let dailyBoard = "com.keremsekerci.snakedoku.daily_time"
    /// Each needle adds this many seconds to the leaderboard time.
    nonisolated static let needlePenalty = 30

    @Published private(set) var signedIn = false
    private var asked = false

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
            }
        }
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

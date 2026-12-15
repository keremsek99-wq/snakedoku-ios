import Foundation

/// Counts play sessions so the first one stays free of system questions (1.3.1).
///
/// A session starts at every cold launch, and again when the app comes back after
/// half an hour or more in the background. In the first session Purl asks for nothing:
/// no tracking or consent form, no Game Center sign-in, no notification permission,
/// no rating sheet. Players who already had progress before this version count as
/// past their first session.
enum PlaySession {
    static let countKey = "playSessionCount"
    static let backgroundKey = "playSessionBackgroundAt"
    /// Time away that makes the next return a new session.
    static let gap: TimeInterval = 30 * 60

    static var count: Int { UserDefaults.standard.integer(forKey: countKey) }
    /// True during the very first session after install.
    static var isFirst: Bool {
        #if DEBUG
        // CI screenshots: a returning player unless `-firstSession YES`.
        if UserDefaults.standard.string(forKey: "seedState") != nil {
            return UserDefaults.standard.bool(forKey: "firstSession")
        }
        #endif
        return count <= 1
    }

    /// Cold launch: always a new session.
    static func coldLaunch(levelsSolved: Int, defaults: UserDefaults = .standard) {
        var n = defaults.integer(forKey: countKey)
        // An update from 1.3 or earlier: the player is not new.
        if n == 0 && levelsSolved > 0 { n = 1 }
        defaults.set(n + 1, forKey: countKey)
        defaults.removeObject(forKey: backgroundKey)
    }

    static func wentToBackground(now: Date = Date(), defaults: UserDefaults = .standard) {
        defaults.set(now.timeIntervalSince1970, forKey: backgroundKey)
    }

    /// Back in the foreground: a new session when the app was away long enough.
    static func becameActive(now: Date = Date(), defaults: UserDefaults = .standard) {
        guard defaults.object(forKey: backgroundKey) != nil else { return }
        let away = now.timeIntervalSince1970 - defaults.double(forKey: backgroundKey)
        defaults.removeObject(forKey: backgroundKey)
        if away >= gap {
            defaults.set(defaults.integer(forKey: countKey) + 1, forKey: countKey)
        }
    }
}

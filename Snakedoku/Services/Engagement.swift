import Foundation
import UserNotifications

/// Local reminders for the daily patch (1.3). Nothing leaves the device.
///
/// - Quiet first: after the prologue, iOS is asked for provisional permission, which
///   needs no prompt and delivers reminders to Notification Center only. "Remind me"
///   (patch card, level 5 panel, Settings) asks for full banners.
/// - Rescheduled on every visit and when the app goes to the background, so the
///   schedule always counts from the last visit: days +1, +2, +3, +5 and +7 around the
///   hour the player usually opens Purl, then silence until they come back.
/// - Today: one nudge before the daily patch closes (midnight UTC) when a streak of
///   2 or more is at risk; otherwise today's reminder if today's patch is still open.
/// - Tapping a reminder opens today's patch.
enum Reminders {
    static let onKey = "dailyReminderOn"
    static let askedKey = "dailyReminderAsked"
    static let offKey = "dailyReminderOff"
    static let hoursKey = "playHours"
    static let threadID = "purl.daily"
    private static let prefix = "purl.daily."

    enum Kind: String, CaseIterable {
        case daily, streak, cat, chapter, quilt, last
    }

    struct Plan: Equatable {
        let date: Date
        let kind: Kind
    }

    /// What the copy can mention.
    struct Context: Equatable {
        var streak: Int = 0
        var solvedToday: Bool = false
        /// Patches left until this chapter's memory (1 means the next patch opens it).
        var patchesToMemory: Int = Chapter.size
        var chapterTitle: String = ""
        var patchesStitched: Int = 0
    }

    /// Reminders are scheduled (quietly or with banners).
    static var isOn: Bool { UserDefaults.standard.bool(forKey: onKey) }
    /// Full permission was asked once (soft card answered or Settings used).
    static var wasAsked: Bool { UserDefaults.standard.bool(forKey: askedKey) }
    /// Turned off in Settings: no quiet reminders either.
    static var isOff: Bool { UserDefaults.standard.bool(forKey: offKey) }

    static func markAsked() {
        UserDefaults.standard.set(true, forKey: askedKey)
    }

    /// CI screenshots never touch notification permissions.
    private static var inScreenshots: Bool {
        #if DEBUG
        return UserDefaults.standard.string(forKey: "seedState") != nil
        #else
        return false
        #endif
    }

    /// Quiet reminders from the first visit after the prologue, without a prompt.
    static func prepareQuiet(_ progress: ProgressStore) {
        guard !isOff, !isOn, !inScreenshots else { return }
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            center.requestAuthorization(options: [.alert, .sound, .provisional]) { granted, _ in
                DispatchQueue.main.async {
                    guard granted else { return }
                    UserDefaults.standard.set(true, forKey: onKey)
                    reschedule(progress)
                }
            }
        }
    }

    /// Asks iOS for full banners; `completion(true)` when reminders are on.
    static func enable(_ progress: ProgressStore, completion: @escaping (Bool) -> Void) {
        markAsked()
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
            DispatchQueue.main.async {
                UserDefaults.standard.set(granted, forKey: onKey)
                if granted {
                    UserDefaults.standard.set(false, forKey: offKey)
                    reschedule(progress)
                }
                completion(granted)
            }
        }
    }

    /// True when iOS delivers Purl's reminders quietly (provisional), so Settings can offer banners.
    static func checkQuiet(_ completion: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            let quiet = settings.authorizationStatus == .provisional
            DispatchQueue.main.async { completion(quiet) }
        }
    }

    static func disable() {
        UserDefaults.standard.set(false, forKey: onKey)
        UserDefaults.standard.set(true, forKey: offKey)
        clear()
    }

    /// Remembers the local hour of this visit (the last 10 visits).
    static func recordVisit(now: Date = Date(), calendar: Calendar = .current) {
        var hours = UserDefaults.standard.array(forKey: hoursKey) as? [Int] ?? []
        hours.append(calendar.component(.hour, from: now))
        UserDefaults.standard.set(Array(hours.suffix(10)), forKey: hoursKey)
    }

    /// The hour the player usually opens Purl: the median of recent visits, kept
    /// between 9:00 and 21:00. 19:00 before there is any history.
    static func preferredHour(_ hours: [Int]) -> Int {
        guard !hours.isEmpty else { return 19 }
        let sorted = hours.sorted()
        return min(21, max(9, sorted[sorted.count / 2]))
    }

    static func context(from progress: ProgressStore, now: Date = Date()) -> Context {
        let level = progress.data.level
        let chapter = Chapter(level: level)
        return Context(streak: progress.streak(today: now),
                       solvedToday: progress.result(for: PackStore.dayKey(now)) != nil,
                       patchesToMemory: max(1, chapter.lastLevel - level + 1),
                       chapterTitle: chapter.title,
                       patchesStitched: progress.data.levelsSolved)
    }

    static func reschedule(_ progress: ProgressStore, now: Date = Date()) {
        guard isOn else { return }
        let context = context(from: progress, now: now)
        let hour = preferredHour(UserDefaults.standard.array(forKey: hoursKey) as? [Int] ?? [])
        let plans = plan(context, now: now, hour: hour)
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let old = requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: old)
            for item in plans {
                let text = copy(item.kind, context, closes: dailyReset(after: now))
                let content = UNMutableNotificationContent()
                content.title = text.title
                content.body = text.body
                content.sound = .default
                content.threadIdentifier = threadID
                content.userInfo = ["route": "daily", "kind": item.kind.rawValue]
                let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: item.date)
                let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                let id = prefix + item.kind.rawValue + "." + String(Int(item.date.timeIntervalSince1970))
                center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            }
        }
    }

    /// When today's daily patch closes: the next midnight UTC.
    static func dailyReset(after now: Date) -> Date {
        let utc = PackStore.dailyCalendar
        let start = utc.startOfDay(for: now)
        return utc.date(byAdding: .day, value: 1, to: start) ?? now.addingTimeInterval(86_400)
    }

    /// The reminders to schedule from `now`. Pure, for tests.
    static func plan(_ context: Context, now: Date, hour: Int, calendar: Calendar = .current) -> [Plan] {
        var out: [Plan] = []
        let start = calendar.startOfDay(for: now)
        let soonest = now.addingTimeInterval(15 * 60)

        func at(_ dayOffset: Int, _ h: Int) -> Date? {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: start) else { return nil }
            return calendar.date(bySettingHour: h, minute: 0, second: 0, of: day)
        }

        if !context.solvedToday {
            let reset = dailyReset(after: now)
            if context.streak >= 2 {
                // Three hours before the patch closes, kept to waking hours.
                var fire = reset.addingTimeInterval(-3 * 3600)
                let local = calendar.component(.hour, from: fire)
                if local >= 22 || local < 9, let evening = at(0, 20) { fire = evening }
                if fire > soonest && fire < reset { out.append(Plan(date: fire, kind: .streak)) }
            } else if let today = at(0, hour), today > soonest, today < reset {
                out.append(Plan(date: today, kind: .daily))
            }
        }

        let later: [(Int, Kind)] = [
            (1, .daily),
            (2, .cat),
            (3, context.patchesToMemory <= 5 ? .chapter : .quilt),
            (5, context.patchesToMemory <= 5 ? .quilt : .chapter),
            (7, .last),
        ]
        for (offset, kind) in later {
            if let date = at(offset, hour), date > soonest { out.append(Plan(date: date, kind: kind)) }
        }
        return out
    }

    /// Title and body for a reminder.
    static func copy(_ kind: Kind, _ context: Context, closes: Date) -> (title: String, body: String) {
        switch kind {
        case .daily:
            return (String(localized: "Today's patch is ready"),
                    String(localized: "Nine left a fresh patch on the table. One thread, every hole."))
        case .streak:
            let time = closes.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(AppLocale.current))
            return (String(localized: "Keep your \(context.streak)-day streak"),
                    String(localized: "Today's patch is still open until \(time)."))
        case .cat:
            return (String(localized: "Düğüm is sitting on the quilt"),
                    String(localized: "A new patch is waiting under the cat. One thread, every hole."))
        case .chapter:
            let title = context.patchesToMemory <= 1
                ? String(localized: "One patch to the next memory")
                : String(localized: "\(context.patchesToMemory) patches to the next memory")
            return (title, String(localized: "Nine has one more story to tell from \(context.chapterTitle)."))
        case .quilt:
            return (String(localized: "Your quilt has room for more"),
                    context.patchesStitched >= 2
                        ? String(localized: "\(context.patchesStitched) patches stitched so far. Today's puzzle takes a few minutes.")
                        : String(localized: "Today's puzzle takes a few minutes. One thread, every hole."))
        case .last:
            return (String(localized: "Nine kept your thread"),
                    String(localized: "Today's patch is on the table whenever you're ready."))
        }
    }

    private static func clear() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }
}

extension Notification.Name {
    /// A reminder was tapped: open today's patch.
    static let purlOpenDaily = Notification.Name("purl.openDaily")
    /// A pin was earned: Game Center catches up.
    static let purlBadgesChanged = Notification.Name("purl.badgesChanged")
}

/// Receives reminder taps. A tap that cold-launches the app is kept until home asks for it.
@MainActor
final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationRouter()
    private(set) var pendingDaily = false

    func install() {
        UNUserNotificationCenter.current().delegate = self
    }

    func takePendingDaily() -> Bool {
        defer { pendingDaily = false }
        return pendingDaily
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let kind = response.notification.request.content.userInfo["kind"] as? String ?? "daily"
        Task { @MainActor in
            Analytics.signal("Reminder.opened", ["kind": kind])
            NotificationRouter.shared.markPending()
            NotificationCenter.default.post(name: .purlOpenDaily, object: nil)
        }
        completionHandler()
    }

    private func markPending() {
        pendingDaily = true
    }

    /// While Purl is open, reminders stay out of the way.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([])
    }
}

/// When to ask for an App Store rating with Apple's sheet (`requestReview`).
/// iOS still decides whether the sheet appears. No custom rating screen.
///
/// A solve counts only after real play: 8 levels finished (the tutorial is
/// levels 1–3) and 2 days since first launch, so a first-day binge waits.
/// Never on a tutorial level, and never on a win that is about to show an ad
/// or another ask (the reminder card, the Remove ads offer).
/// At most once per version, and not again until 120 days have passed, so a
/// quick update does not spend Apple's three-a-year sheet.
enum ReviewMoments {
    static let firstLaunchKey = "reviewFirstLaunch"
    static let askedVersionKey = "reviewAskedVersion"
    static let askedAtKey = "reviewAskedAt"

    /// Past the three tutorial levels, with a few more wins behind them.
    static let minimumSolves = 8
    /// A couple of days with the app installed. Same-day binges wait.
    static let minimumAge: TimeInterval = 2 * 24 * 60 * 60
    /// Across versions. Apple shows the sheet at most three times a year.
    static let cooldown: TimeInterval = 120 * 24 * 60 * 60
    /// Levels 1–3 draw a guiding hand. A solve there is still onboarding.
    static let tutorialThroughLevel = 3

    /// Flags from the earlier one-time asks. Treated as already asked on this
    /// version so a player who saw the old sheet is not asked again immediately.
    private static let legacyKeys = ["reviewAskedChapter", "reviewAskedStreak", "reviewAskedLevel"]

    struct Decision: Equatable {
        var levelsSolved: Int
        var level: Int?
        var firstLaunch: Date?
        var now: Date
        var version: String
        var askedVersion: String?
        var askedAt: Date?
        var adWillShow: Bool
        var competingPrompt: Bool
        var screenshotMode: Bool
    }

    /// Pure. Does not read or write defaults.
    static func isDue(_ decision: Decision) -> Bool {
        guard !decision.screenshotMode, !decision.adWillShow, !decision.competingPrompt else { return false }
        if let level = decision.level, level <= tutorialThroughLevel { return false }
        guard decision.levelsSolved >= minimumSolves else { return false }
        guard let first = decision.firstLaunch,
              decision.now.timeIntervalSince(first) >= minimumAge else { return false }
        guard !decision.version.isEmpty, decision.askedVersion != decision.version else { return false }
        if let askedAt = decision.askedAt, decision.now.timeIntervalSince(askedAt) < cooldown { return false }
        return true
    }

    /// Starts the two-day clock on the first launch that has no saved date.
    /// A player who already has enough solves (an update) is counted as past
    /// that wait: the install date was never stored before.
    static func noteFirstLaunch(levelsSolved: Int, now: Date = Date(), defaults: UserDefaults = .standard) {
        guard defaults.object(forKey: firstLaunchKey) == nil else { return }
        let start = levelsSolved >= minimumSolves ? now.addingTimeInterval(-minimumAge) : now
        defaults.set(start.timeIntervalSince1970, forKey: firstLaunchKey)
    }

    /// Whether this solve may ask. Does not record the ask; call `markAsked`
    /// only when the sheet is actually requested, so a skipped moment can try later.
    static func isDueNow(levelsSolved: Int, level: Int?, adWillShow: Bool, competingPrompt: Bool,
                         screenshotMode: Bool = false, now: Date = Date(), version: String? = nil,
                         defaults: UserDefaults = .standard) -> Bool {
        guard !screenshotMode else { return false }
        let version = version ?? appVersion()
        noteFirstLaunch(levelsSolved: levelsSolved, now: now, defaults: defaults)
        migrateLegacy(version: version, now: now, defaults: defaults)
        return isDue(Decision(
            levelsSolved: levelsSolved,
            level: level,
            firstLaunch: storedDate(firstLaunchKey, defaults),
            now: now,
            version: version,
            askedVersion: defaults.string(forKey: askedVersionKey),
            askedAt: storedDate(askedAtKey, defaults),
            adWillShow: adWillShow,
            competingPrompt: competingPrompt,
            screenshotMode: false
        ))
    }

    static func markAsked(now: Date = Date(), version: String? = nil, defaults: UserDefaults = .standard) {
        let version = version ?? appVersion()
        guard !version.isEmpty else { return }
        defaults.set(version, forKey: askedVersionKey)
        defaults.set(now.timeIntervalSince1970, forKey: askedAtKey)
    }

    static func appVersion() -> String {
        let raw = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func migrateLegacy(version: String, now: Date, defaults: UserDefaults) {
        guard !version.isEmpty, defaults.string(forKey: askedVersionKey) == nil else { return }
        guard legacyKeys.contains(where: { defaults.bool(forKey: $0) }) else { return }
        defaults.set(version, forKey: askedVersionKey)
        defaults.set(now.timeIntervalSince1970, forKey: askedAtKey)
    }

    private static func storedDate(_ key: String, _ defaults: UserDefaults) -> Date? {
        guard defaults.object(forKey: key) != nil else { return nil }
        return Date(timeIntervalSince1970: defaults.double(forKey: key))
    }
}

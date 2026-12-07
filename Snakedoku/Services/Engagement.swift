import Foundation
import UserNotifications

/// Opt-in local reminder for the daily patch. Nothing leaves the device.
/// Rescheduled on every visit: the next 7 days at 10:00 local time, skipping
/// today when today's patch is already stitched.
enum Reminders {
    static let onKey = "dailyReminderOn"
    static let askedKey = "dailyReminderAsked"
    private static let prefix = "purl.daily."

    static var isOn: Bool { UserDefaults.standard.bool(forKey: onKey) }
    static var wasAsked: Bool { UserDefaults.standard.bool(forKey: askedKey) }

    static func markAsked() {
        UserDefaults.standard.set(true, forKey: askedKey)
    }

    /// Asks iOS for permission; `completion(true)` when reminders are on.
    static func enable(solvedToday: Bool, completion: @escaping (Bool) -> Void) {
        markAsked()
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
            DispatchQueue.main.async {
                UserDefaults.standard.set(granted, forKey: onKey)
                if granted { reschedule(solvedToday: solvedToday) }
                completion(granted)
            }
        }
    }

    static func disable() {
        UserDefaults.standard.set(false, forKey: onKey)
        clear()
    }

    static func reschedule(solvedToday: Bool, now: Date = Date(), calendar: Calendar = .current) {
        guard isOn else { return }
        clear()
        let center = UNUserNotificationCenter.current()
        for date in fireDates(solvedToday: solvedToday, now: now, calendar: calendar) {
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Today's patch is ready")
            content.body = String(localized: "Nine left a fresh patch on the table. One thread, every hole.")
            content.sound = .default
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            let id = prefix + PackStore.dayKey(date, calendar: calendar)
            center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }

    /// 10:00 local on each of the next 7 days; today only if it is still ahead and unsolved.
    static func fireDates(solvedToday: Bool, now: Date, calendar: Calendar, days: Int = 7) -> [Date] {
        var out: [Date] = []
        let start = calendar.startOfDay(for: now)
        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start),
                  let fire = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: day) else { continue }
            if offset == 0 && (solvedToday || fire <= now) { continue }
            out.append(fire)
        }
        return out
    }

    private static func clear() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }
}

/// When to ask for an App Store rating: two warm moments, each at most once.
enum ReviewMoments {
    static let chapterKey = "reviewAskedChapter"
    static let streakKey = "reviewAskedStreak"

    static func shouldAskAfterChapter(_ number: Int) -> Bool {
        guard number >= 1, !UserDefaults.standard.bool(forKey: chapterKey) else { return false }
        UserDefaults.standard.set(true, forKey: chapterKey)
        return true
    }

    static func shouldAskAfterStreak(_ streak: Int) -> Bool {
        guard streak >= 3, !UserDefaults.standard.bool(forKey: streakKey) else { return false }
        UserDefaults.standard.set(true, forKey: streakKey)
        return true
    }
}

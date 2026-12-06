import Foundation

/// One calendar month of daily patches, laid out Monday-first.
struct MonthQuilt: Equatable, Hashable, Identifiable {
    let year: Int
    let month: Int

    var id: String { String(format: "%04d-%02d", year, month) }

    init(year: Int, month: Int) {
        self.year = year
        self.month = min(12, max(1, month))
    }

    init(date: Date, calendar: Calendar = PackStore.dailyCalendar) {
        let parts = calendar.dateComponents([.year, .month], from: date)
        self.init(year: parts.year ?? 2026, month: parts.month ?? 1)
    }

    /// From a "yyyy-MM-dd" day key.
    init?(dayKey: String) {
        let parts = dayKey.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        self.init(year: parts[0], month: parts[1])
    }

    func firstDay(calendar: Calendar = PackStore.dailyCalendar) -> Date? {
        calendar.date(from: DateComponents(year: year, month: month, day: 1, hour: 12))
    }

    func dayCount(calendar: Calendar = PackStore.dailyCalendar) -> Int {
        guard let first = firstDay(calendar: calendar),
              let range = calendar.range(of: .day, in: .month, for: first) else { return 30 }
        return range.count
    }

    /// Empty slots before day 1 when weeks start on Monday.
    func leadingBlanks(calendar: Calendar = PackStore.dailyCalendar) -> Int {
        guard let first = firstDay(calendar: calendar) else { return 0 }
        let weekday = calendar.component(.weekday, from: first) // 1 = Sunday
        return (weekday + 5) % 7
    }

    func key(day: Int) -> String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    func title(calendar: Calendar = PackStore.dailyCalendar) -> String {
        guard let first = firstDay(calendar: calendar) else { return id }
        var style = Date.FormatStyle.dateTime.month(.wide).year().locale(AppLocale.current)
        style.timeZone = calendar.timeZone
        return first.formatted(style)
    }

    func stitched(in results: [String: DailyResult]) -> Int {
        results.keys.filter { $0.hasPrefix(id + "-") }.count
    }

    /// Months that have at least one stitched daily patch, plus the current month; newest first.
    static func months(with results: [String: DailyResult], today: Date = Date(), calendar: Calendar = PackStore.dailyCalendar) -> [MonthQuilt] {
        var set = Set(results.keys.compactMap { MonthQuilt(dayKey: $0) })
        set.insert(MonthQuilt(date: today, calendar: calendar))
        return set.sorted { ($0.year, $0.month) > ($1.year, $1.month) }
    }
}

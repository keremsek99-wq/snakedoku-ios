import Foundation

/// The language the interface is shown in: the bundle's chosen localization, not the
/// device region. Dates, month names and upper-cased kickers follow it so they match
/// the rest of the text (a German phone in a Turkish region still reads German).
enum AppLocale {
    static let current = Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en")

    /// Weekday initials, Monday first ("M T W T F S S", "Pzt…" style in Turkish).
    static func weekdayLetters(locale: Locale = current) -> [String] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        let sundayFirst = calendar.veryShortStandaloneWeekdaySymbols
        guard sundayFirst.count == 7 else { return ["M", "T", "W", "T", "F", "S", "S"] }
        return Array(sundayFirst[1...]) + [sundayFirst[0]]
    }
}

extension String {
    /// Looks up a key only known at run time (story captions, chapter and yarn names).
    /// Falls back to the English key when a translation is missing.
    var localized: String {
        Bundle.main.localizedString(forKey: self, value: self, table: nil)
    }

    /// Upper-cased by the interface language's rules (Turkish i → İ).
    var kicker: String {
        uppercased(with: AppLocale.current)
    }
}

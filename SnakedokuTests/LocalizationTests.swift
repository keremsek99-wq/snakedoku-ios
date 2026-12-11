import XCTest
@testable import Snakedoku

/// 1.1 ships Turkish, German, French, Spanish, Japanese and Korean next to English.
final class LocalizationTests: XCTestCase {
    private let languages = ["tr", "de", "fr", "es", "ja", "ko"]

    /// The compiled string table for one language, read straight from the app bundle.
    private func table(_ lang: String, _ name: String = "Localizable") -> [String: String] {
        guard let path = Bundle.main.path(forResource: name, ofType: "strings", inDirectory: nil, forLocalization: lang),
              let dict = NSDictionary(contentsOfFile: path) as? [String: String] else { return [:] }
        return dict
    }

    func testEveryLanguageShips() {
        // English must be a declared localization too, or an English-first user with
        // German as a second language would get German.
        XCTAssertTrue(Bundle.main.localizations.contains("en"), "\(Bundle.main.localizations)")
        XCTAssertGreaterThan(table("en").count, 150)
        for lang in languages {
            XCTAssertGreaterThan(table(lang).count, 150, lang)
            XCTAssertNotNil(table(lang, "InfoPlist")["NSUserTrackingUsageDescription"], "\(lang) ATT prompt")
        }
    }

    /// Chapter titles, yarn names and story captions are looked up by key at run time,
    /// so the compiler can't catch a missing one.
    func testRuntimeKeysAreTranslated() {
        let keys = Chapter.story + Yarn.all.map(\.name) + SewingBox.everything.map(\.name)
            + PrologueScenes.captions + Memories.captions.values.flatMap { $0 }
            + Badges.all.flatMap { [$0.title, $0.detail] + ($0.hint.map { [$0] } ?? []) }
        for lang in languages {
            let strings = table(lang)
            for key in keys {
                XCTAssertNotNil(strings[key], "\(lang): \(key)")
            }
        }
    }

    func testFormatSpecifiersMatch() throws {
        let pattern = try NSRegularExpression(pattern: "%(?:\\d+\\$)?(lld|@)")
        func specifiers(_ s: String) -> [String] {
            pattern.matches(in: s, range: NSRange(s.startIndex..., in: s))
                .map { (s as NSString).substring(with: $0.range(at: 1)) }
                .sorted()
        }
        for lang in languages {
            for (key, value) in table(lang) {
                XCTAssertEqual(specifiers(key), specifiers(value), "\(lang): \(key)")
            }
        }
    }

    func testGlossaryNamesStayUntranslated() {
        for lang in languages {
            let strings = table(lang)
            XCTAssertTrue(strings["Ads are off. Thank you for supporting Purl."]?.contains("Purl") ?? false, lang)
            XCTAssertTrue(strings["New: Nine's sewing box"]?.contains("Nine") ?? false, lang)
        }
    }

    func testTurkishKickerUsesDottedCapitalI() {
        XCTAssertEqual("bölüm iki".uppercased(with: Locale(identifier: "tr")), "BÖLÜM İKİ")
    }

    func testWeekdayLettersStartOnMonday() {
        XCTAssertEqual(AppLocale.weekdayLetters(locale: Locale(identifier: "en")), ["M", "T", "W", "T", "F", "S", "S"])
        XCTAssertEqual(AppLocale.weekdayLetters(locale: Locale(identifier: "ja")).first, "月")
        XCTAssertEqual(AppLocale.weekdayLetters(locale: Locale(identifier: "ko")).count, 7)
    }

    func testMissingKeyFallsBackToEnglish() {
        XCTAssertEqual("Not a real key".localized, "Not a real key")
    }
}

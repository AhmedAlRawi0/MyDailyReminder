import Foundation
import HadithCore
import Testing
@testable import MyDailyHadith

/// Every interface string is in English, French and Arabic (CLAUDE.md conventions), and plurals read correctly.
struct LocalizationTests {
    nonisolated(unsafe) static let catalog: [String: Any] = {  // read-only after first load
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Shared/Localizable.xcstrings")
        return try! JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
    }()

    @Test func everyStringIsTranslated() {
        let strings = Self.catalog["strings"] as! [String: [String: Any]]
        #expect(strings.count > 100)
        for (key, entry) in strings {
            #expect((entry["extractionState"] as? String) != "stale", "stale: \(key)")
            let locs = entry["localizations"] as? [String: Any] ?? [:]
            for lang in ["fr", "ar"] {
                #expect(locs[lang] != nil, "\(lang) missing: \(key)")
            }
        }
    }

    private func bundle(_ lang: String) throws -> Bundle {
        let path = try #require(Bundle.main.path(forResource: lang, ofType: "lproj"), "no \(lang).lproj in the app")
        return try #require(Bundle(path: path))
    }

    @Test func pluralsReadCorrectly() throws {
        let en = try bundle("en"), fr = try bundle("fr"), ar = try bundle("ar")
        let enL = Locale(identifier: "en"), frL = Locale(identifier: "fr"), arL = Locale(identifier: "ar")
        let n = "\u{00A0}"
        // iOS wraps interpolated text in direction isolates (U+2068, U+2069); compare without them.
        func clean(_ s: String) -> String { s.replacingOccurrences(of: "\u{2068}", with: "").replacingOccurrences(of: "\u{2069}", with: "") }
        #expect(clean(String(localized: "\(1) hadiths mention “\("x")”", bundle: en, locale: enL)) == "1 hadith mentions “x”")
        #expect(clean(String(localized: "\(242) hadiths mention “\("mercy")”", bundle: en, locale: enL)) == "242 hadiths mention “mercy”")
        #expect(clean(String(localized: "\(1) hadiths mention “\("x")”", bundle: fr, locale: frL)) == "1 hadith mentionne «\(n)x\(n)»")
        #expect(clean(String(localized: "\(2) hadiths mention “\("رحمة")”", bundle: ar, locale: arL)) == "حديثان يذكران «رحمة»")
        let five = clean(String(localized: "\(5) hadiths", bundle: ar, locale: arL))
        #expect(five.hasSuffix("أحاديث"), "\(five)")
        #expect(clean(String(localized: "\(11) hadiths", bundle: ar, locale: arL)).hasSuffix("حديثًا"))
        #expect(String(localized: "\(1) hadiths", bundle: en, locale: enL) == "1 hadith")
        #expect(String(localized: "\(3) saved", bundle: fr, locale: frL) == "3 enregistrés")
    }

    @Test func savedActionHasItsOwnKey() throws {
        #expect(String(localized: "Saved.action", bundle: try bundle("en")) == "Saved")
        #expect(String(localized: "Saved.action", bundle: try bundle("fr")) == "Enregistré")
        #expect(String(localized: "Saved", bundle: try bundle("fr")) == "Enregistrés")
    }
}

extension LocalizationTests {
    @Test func arabicNameUnderTheIcon() throws {
        let ar = try #require(Bundle.main.path(forResource: "ar", ofType: "lproj").flatMap(Bundle.init(path:)))
        let fr = try #require(Bundle.main.path(forResource: "fr", ofType: "lproj").flatMap(Bundle.init(path:)))
        #expect(ar.localizedString(forKey: "CFBundleDisplayName", value: nil, table: "InfoPlist") == "حديث اليوم")
        #expect(fr.localizedString(forKey: "CFBundleDisplayName", value: nil, table: "InfoPlist") == "MyDailyHadith")
        #expect(String(localized: "MyDailyHadith", bundle: ar, locale: Locale(identifier: "ar")) == "حديث اليوم")
    }
}

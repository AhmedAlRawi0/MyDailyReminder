import Foundation
import Testing
@testable import HadithCore

/// Display rules and the daily pick, from tests/vectors/core.json.
struct DisplayVectors: Decodable {
    struct StringCase: Decodable { let `in`: String; let out: String }
    struct BoolCase: Decodable { let `in`: String; let out: Bool }
    struct LinesCase: Decodable { let `in`: String; let out: [String] }
    struct Pick: Decodable {
        struct Case: Decodable { let day: Int; let all: Int?; let available: Int? }
        let order: [Int]; let available: [Int]; let cases: [Case]
    }
    let unwrapped: [StringCase]
    let isLongGrade: [BoolCase]
    let benefitLines: [LinesCase]
    let hasContent: [BoolCase]
    let dailyPick: Pick

    static let shared: DisplayVectors = {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("tests/vectors/core.json")
        return try! JSONDecoder().decode(DisplayVectors.self, from: Data(contentsOf: url))
    }()
}

@Test func unwrappedMatchesVectors() {
    for v in DisplayVectors.shared.unwrapped { #expect(DisplayText.unwrapped(v.in) == v.out, "\(v.in)") }
}

@Test func longGradeMatchesVectors() {
    for v in DisplayVectors.shared.isLongGrade { #expect(DisplayText.isLongGrade(v.in) == v.out, "\(v.in)") }
}

@Test func benefitLinesMatchVectors() {
    for v in DisplayVectors.shared.benefitLines { #expect(DisplayText.benefitLines(v.in) == v.out, "\(v.in)") }
}

@Test func hasContentMatchesVectors() {
    for v in DisplayVectors.shared.hasContent { #expect(DisplayText.hasContent(v.in) == v.out, "\(v.in)") }
}

@Test func dailyPickMatchesVectors() {
    let p = DisplayVectors.shared.dailyPick
    let all = DailyPick(order: p.order, available: { _ in true })
    let some = DailyPick(order: p.order, available: Set(p.available).contains)
    for c in p.cases {
        #expect(all.hadithID(dayNumber: c.day) == c.all, "day \(c.day)")
        #expect(some.hadithID(dayNumber: c.day) == c.available, "day \(c.day), French")
    }
    #expect(DailyPick(order: [], available: { _ in true }).hadithID(dayNumber: 3) == nil)
}

@Test func settingsRoundTripAndClamp() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let store = SettingsStore(directory: dir)
    #expect(store.load() == .default)
    try store.save(Settings(textScale: 1.37, showArabic: false))
    #expect(store.load() == Settings(textScale: 1.4, showArabic: false))
    #expect(Settings(textScale: 9, showArabic: true).textScale == 2.0)
    #expect(Settings(textScale: 0.1, showArabic: true).textScale == 0.8)
    try Data("not json".utf8).write(to: store.url)
    #expect(store.load() == .default)
    try FileManager.default.removeItem(at: dir)
}

@Test func translationFallsBackToEnglishForFrench() {
    let en = HadithFields(title: "t", hadithText: "x", explanation: "", benefits: "", grade: "g", takhrij: "k", link: nil)
    let r = HadithRecord(id: 1, gradeClass: .authentic, hasFrench: false, fields: [.en: en])
    #expect(r.translation(for: .ar) == nil)
    #expect(r.translation(for: .en)?.isFallback == false)
    #expect(r.translation(for: .fr)?.language == .en)
    #expect(r.translation(for: .fr)?.isFallback == true)
}

struct WidgetVectors: Decodable {
    struct Pick: Decodable {
        struct Case: Decodable { let day: Int; let all: Int?; let available: Int? }
        let order: [Int]; let available: [Int]; let fitting: [Int]; let cases: [Case]
    }
    struct Reminder: Decodable { let `in`: String; let out: String? }
    let widgetPick: Pick
    let reminderBody: [Reminder]

    static let shared: WidgetVectors = {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("tests/vectors/core.json")
        return try! JSONDecoder().decode(WidgetVectors.self, from: Data(contentsOf: url))
    }()
}

@Test func widgetPickMatchesVectors() {
    let v = WidgetVectors.shared.widgetPick
    let all = WidgetPick(daily: DailyPick(order: v.order, available: { _ in true }), fitting: v.fitting)
    let some = WidgetPick(daily: DailyPick(order: v.order, available: Set(v.available).contains), fitting: v.fitting)
    for c in v.cases {
        #expect(all.hadithID(dayNumber: c.day) == c.all, "day \(c.day)")
        #expect(some.hadithID(dayNumber: c.day) == c.available, "day \(c.day), French")
    }
    #expect(WidgetPick(daily: DailyPick(order: [], available: { _ in true }), fitting: []).hadithID(dayNumber: 0) == nil)
}

@Test func reminderBodyMatchesVectors() {
    for v in WidgetVectors.shared.reminderBody { #expect(ReminderText.body(forTitle: v.in) == v.out, "\(v.in)") }
}

@Test func reminderSettingsDecodeFromOlderFiles() throws {
    let old = Data(#"{"showArabic":false,"textScale":1.2}"#.utf8)
    let s = try JSONDecoder().decode(Settings.self, from: old)
    #expect(s == Settings(textScale: 1.2, showArabic: false, reminderEnabled: false, reminderMinutes: 420))
    #expect(Settings(textScale: 1, showArabic: true, reminderEnabled: true, reminderMinutes: 5000).reminderMinutes == 1439)
}

@Test func everyLayoutShowsATitle() {
    for kind in WidgetKind.allCases {
        for lang in ContentLanguage.allCases {
            let l = WidgetLayout.layout(kind, interface: lang)
            #expect(l.arabic != nil || l.translation != nil)
            #expect(lang == .ar ? l.arabic != nil : l.translation != nil)
        }
    }
}

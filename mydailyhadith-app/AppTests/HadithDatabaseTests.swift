import Foundation
import HadithCore
import Testing
@testable import MyDailyHadith

/// The app's database layer returns exactly the source text (SPEC 3.1), read through the same
/// code the screens use, compared with data/build/hadiths.json from the data build.
@MainActor
struct HadithDatabaseTests {
    let db = try! HadithDatabase.bundled()

    static let source: SourceFile = {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("data/build/hadiths.json")
        return try! JSONDecoder().decode(SourceFile.self, from: Data(contentsOf: url))
    }()

    @Test func everyRecordMatchesTheSource() {
        var compared = 0
        for h in Self.source.hadiths {
            let r = db.hadith(id: h.id)
            for (language, expected) in [(ContentLanguage.en, h.en), (.fr, h.fr), (.ar, h.ar)] {
                #expect(bytes(of: r?.fields[language]) == bytes(of: expected), "hadith \(h.id) \(language)")
            }
            compared += 1
        }
        #expect(compared == 3582)
        #expect(db.allIDs() == Self.source.hadiths.map(\.id))
    }

    private func bytes(of fields: HadithFields?) -> [Data?]? {
        fields.map { f in
            [f.title, f.hadithText, f.explanation, f.benefits, f.grade, f.takhrij, f.link].map { $0.map { Data($0.utf8) } }
        }
    }

    @Test func dailyOrderIsThePool() {
        let order = db.dailyOrder()
        #expect(order.count == 751)
        let translated = Set(Self.source.hadiths.filter { $0.en != nil }.map(\.id))
        #expect(Set(order).isSubset(of: translated))
        #expect(Set(order).count == order.count)
        #expect(db.frenchIDs().count == 1790)
    }

    @Test func todayResolvesInEveryLanguage() {
        let french = db.frenchIDs()
        let all = DailyPick(order: db.dailyOrder(), available: { _ in true })
        let fr = DailyPick(order: db.dailyOrder(), available: french.contains)
        for day in [-400, 0, 1, 365, 10_000] {
            #expect(all.hadithID(dayNumber: day) != nil)
            if let id = fr.hadithID(dayNumber: day) { #expect(french.contains(id)) } else { Issue.record("no French pick") }
        }
    }

    @Test func topicsAreTheMostSpecific() {
        let id = 5346  // "Every act of goodness is charity"
        let topics = db.topics(of: id)
        #expect(!topics.isEmpty)
        #expect(topics.allSatisfy { $0.title(for: .en) != nil })
    }

    @Test func dayNumberUsesTheLocalDate() {
        let tz = TimeZone(identifier: "Pacific/Auckland")!
        var c = DateComponents(); c.year = 2027; c.month = 1; c.day = 1; c.hour = 0; c.minute = 30
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        #expect(AppModel.dayNumber(for: cal.date(from: c)!, timeZone: tz) == 0)
    }

    @Test func sourceHeaderIsKept() {
        #expect(db.meta("source.en.header")?.contains("PLEASE DON'T REMOVE THIS IMPORTANT INFORMATION") == true)
        #expect(db.meta("source.en.version") == "v1.25.0")
    }
}

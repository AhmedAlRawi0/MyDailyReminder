import Foundation
import HadithCore
import Testing
@testable import MyDailyHadith

/// Search behaviour against the real database (SPEC 5.3).
@MainActor
struct SearchTests {
    let model = AppModel()
    var search: SearchModel { model.search! }

    private func results(_ text: String) -> [Int] {
        search.clearFilters()
        search.text = text
        search.run()
        return search.results
    }

    @Test func titleMatchesComeFirst() {
        let r = results("Whoever does not show mercy to people")
        #expect(r.first == 5439)
    }

    @Test func arabicIgnoresVowelsAndLetterForms() {
        // Typed without tashkeel and with ة, the title is كُلُّ مَعْرُوفٍ صَدَقَةٌ.
        #expect(results("كل معروف صدقة").contains(5346))
        #expect(results("كل معروف صدقه").contains(5346))
    }

    @Test func phraseIsStricterThanWords() {
        let words = results("show mercy")
        let phrase = results("\"show mercy\"")
        #expect(!phrase.isEmpty)
        #expect(Set(phrase).isSubset(of: Set(words)))
        #expect(phrase.count <= words.count)
    }

    @Test func lastWordIsAPrefix() {
        #expect(results("chari").contains(5346))
    }

    @Test func numberOpensThatHadithFirst() {
        #expect(results("5346").first == 5346)
        #expect(results("٥٣٤٦").first == 5346)
        #expect(search.numberHit == 5346)
    }

    @Test func filtersNarrowResults() {
        let all = results("prayer")
        search.grades = [.good]
        let good = search.results
        #expect(!good.isEmpty && good.count < all.count)
        search.grades = []
        search.collections = [.malik]
        #expect(Set(search.results).isSubset(of: Set(all)))
        search.clearFilters()
        search.text = ""
        search.collections = [.malik]
        #expect(search.results.count == 16)  // every hadith citing Malik, with no query
    }

    @Test func topicFilterAndTree() {
        let roots = model.subtopics(of: nil)
        #expect(roots.count == 7)
        let virtues = model.topic(5)
        #expect(virtues?.count == 751)
        search.clearFilters()
        search.text = ""
        search.topicID = 5
        #expect(search.results.count == 751)
    }

    @Test func noMatchIsEmpty() {
        #expect(results("zzqqxx").isEmpty)
    }

    @Test func summariesCarrySourceText() throws {
        _ = results("charity")
        let id = try #require(search.results.first)
        let s = try #require(search.summary(id))
        let r = try #require(model.hadith(id))
        #expect(s.fields[.en]?.title == r.fields[.en]?.title)
        #expect(s.fields[.ar]?.grade == r.fields[.ar]?.grade)
    }
}

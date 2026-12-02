import Foundation
import HadithCore
import Testing
@testable import MyDailyHadith

/// Search behaviour against the real database (SPEC 5.3).
@MainActor
struct SearchTests {
    let model: AppModel
    var search: SearchModel { model.search! }

    init() {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        model = AppModel(interfaceLanguage: .en, settingsStore: SettingsStore(directory: directory))
    }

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
        #expect(virtues?.count == 1022)
        #expect(virtues?.count(requiring: .en) == 751)
        #expect(virtues?.count(requiring: .fr) == 527)
        search.clearFilters()
        search.text = ""
        search.topicID = 5
        #expect(search.results.count == 751)
    }

    @Test(arguments: ContentLanguage.allCases)
    func translatedOnlyFiltersSearchAndTopicCounts(_ language: ContentLanguage) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = SettingsStore(directory: directory)
        let app = AppModel(interfaceLanguage: language, settingsStore: store)
        let search = try #require(app.search)
        let topic = try #require(app.topic(5))
        let required = language == .ar ? nil : language
        let topicCount = language == .en ? 751 : language == .fr ? 527 : 1022
        #expect(app.settings.translatedHadithsOnly)
        #expect(app.requiredTranslation == required)
        let topicMatches = app.topicMatches(5, requiring: app.requiredTranslation)
        #expect(topicMatches.ids.count == topicCount)
        #expect(topicMatches.hiddenCount == 1022 - topicCount)
        #expect(topic.count(requiring: app.requiredTranslation) == topicCount)

        search.text = "3057"
        search.run()
        #expect(search.results == (language == .ar ? [3057] : []))
        #expect(search.hiddenCount == (language == .ar ? 0 : 1))
        search.revealUntranslated()
        #expect(search.results == [3057])
        #expect(search.hiddenCount == 0)
        #expect(app.settings.translatedHadithsOnly)

        search.text = "1751"
        search.run()
        #expect(search.results == (language == .fr ? [] : [1751]))
        #expect(search.hiddenCount == (language == .fr ? 1 : 0))

        app.updateSettings { $0.translatedHadithsOnly = false }
        #expect(!store.load().translatedHadithsOnly)
        #expect(search.results == [1751])
        #expect(app.topicMatches(5, requiring: app.requiredTranslation).ids.count == 1022)
        search.text = "3057"
        search.run()
        #expect(search.results == [3057])
        #expect(search.hiddenCount == 0)

        search.text = try #require(app.hadith(3057)?.arabic?.title)
        search.run()
        #expect(search.results.contains(3057))
        app.updateSettings { $0.translatedHadithsOnly = true }
        #expect(search.results.contains(3057) == (language == .ar))
        #expect(language == .ar || search.hiddenCount > 0)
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

import Foundation
import HadithCore
import Observation

/// Search state and results (SPEC 5.3): a query, filters by grade, collection and topic, and the
/// ranked hadith ids. Runs shortly after typing stops.
@MainActor
@Observable
final class SearchModel {
    var text = "" { didSet { if text != oldValue { showUntranslated = false; schedule() } } }
    var grades: Set<GradeClass> = [] { didSet { if grades != oldValue { resetTranslationOverride() } } }
    var collections: Set<HadithCollection> = [] { didSet { if collections != oldValue { resetTranslationOverride() } } }
    var topicID: Int? { didSet { if topicID != oldValue { resetTranslationOverride() } } }

    private var showUntranslated = false
    private(set) var hiddenCount = 0

    private(set) var query = SearchQuery.parse("")
    private(set) var results: [Int] = []
    /// The hadith whose HadeethEnc number was typed, shown first.
    private(set) var numberHit: Int?

    @ObservationIgnored private unowned let app: AppModel
    @ObservationIgnored private let database: HadithDatabase
    @ObservationIgnored private var pending: Task<Void, Never>?
    @ObservationIgnored private var summaryCache: [Int: HadithSummary] = [:]

    init(app: AppModel, database: HadithDatabase) {
        self.app = app
        self.database = database
    }

    var hasFilters: Bool { !grades.isEmpty || !collections.isEmpty || topicID != nil }
    var isActive: Bool { !query.isEmpty || hasFilters }

    func clearFilters() {
        grades = []
        collections = []
        topicID = nil
    }

    func revealUntranslated() {
        showUntranslated = true
        run()
    }

    func resetTranslationOverride() {
        showUntranslated = false
        run()
    }

    private func schedule() {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            self?.run()
        }
    }

    /// Runs the search now (tests call this directly).
    func run() {
        query = SearchQuery.parse(text)
        var languages: [ContentLanguage] = [.ar]
        if app.interfaceLanguage != .ar { languages.append(app.interfaceLanguage) }

        var ranks: [Int: Int] = [:]
        if let expression = query.matchExpression() {
            let all = database.searchIDs(expression, languages: languages)
            for id in all { ranks[id] = 4 }
            for (rank, column) in ["title", "body", "notes", "takhrij"].enumerated().reversed() {
                guard let e = query.matchExpression(column: column) else { continue }
                for id in database.searchIDs(e, languages: languages) where all.contains(id) { ranks[id] = rank }
            }
        } else if hasFilters {
            for id in database.allIDs() { ranks[id] = 0 }
        }
        if !grades.isEmpty { let keep = database.ids(gradeClasses: grades); ranks = ranks.filter { keep.contains($0.key) } }
        if !collections.isEmpty { let keep = database.ids(collections: collections); ranks = ranks.filter { keep.contains($0.key) } }
        if let topicID { let keep = Set(database.ids(topic: topicID)); ranks = ranks.filter { keep.contains($0.key) } }

        var ordered = SearchRanking.ordered(ranks, dailyPosition: app.dailyPositions)
        numberHit = query.hadithNumber.flatMap { database.exists($0) ? $0 : nil }
        if let hit = numberHit {
            ordered.removeAll { $0 == hit }
            ordered.insert(hit, at: 0)
        }
        let matches = database.translationMatches(ordered, requiring: showUntranslated ? nil : app.requiredTranslation)
        results = matches.ids
        hiddenCount = matches.hiddenCount
    }

    func summary(_ id: Int) -> HadithSummary? {
        if let s = summaryCache[id] { return s }
        // Load a page around the requested row at once.
        let i = results.firstIndex(of: id) ?? 0
        let page = Array(results[i..<min(i + 60, results.count)]).filter { summaryCache[$0] == nil }
        let ids = page.contains(id) ? page : [id] + page
        for (k, v) in database.summaries(ids, languages: ContentLanguage.allCases) { summaryCache[k] = v }
        return summaryCache[id]
    }
}

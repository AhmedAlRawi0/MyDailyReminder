import Foundation
import Testing
@testable import HadithCore

struct SearchVectors: Decodable {
    struct Parsed: Decodable { let terms: [[Value]]; let prefixLast: Bool; let number: Int? }
    enum Value: Decodable, Equatable {
        case string(String), list([String])
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let s = try? c.decode(String.self) { self = .string(s) } else { self = .list(try c.decode([String].self)) }
        }
    }
    struct QueryCase: Decodable { let `in`: String; let out: Parsed; let match: String?; let matchTitle: String? }
    struct HighlightCase: Decodable { let text: String; let query: String; let ranges: [[Int]] }
    struct RankCase: Decodable { let ranks: [String: Int]; let dailyPosition: [String: Int]; let out: [Int] }
    struct TranslationCase: Decodable {
        let language: ContentLanguage
        let settings: Settings
        let required: ContentLanguage?
        let ranked: [Int]
        let available: Set<Int>?
        let out: [Int]
        let hiddenCount: Int
    }

    let translationFilter: [TranslationCase]
    let searchQuery: [QueryCase]
    let highlight: [HighlightCase]
    let rankOrder: [RankCase]

    static let shared: SearchVectors = {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("tests/vectors/core.json")
        return try! JSONDecoder().decode(SearchVectors.self, from: Data(contentsOf: url))
    }()
}

@Test func queriesParseLikeTheVectors() {
    for v in SearchVectors.shared.searchQuery {
        let q = SearchQuery.parse(v.in)
        let expected: [SearchQuery.Term] = v.out.terms.map { pair in
            if case .string("phrase") = pair[0], case .list(let ws) = pair[1] { return .phrase(ws) }
            if case .string(let w) = pair[1] { return .word(w) }
            return .word("?")
        }
        #expect(q.terms == expected, "\(v.in)")
        #expect(q.prefixLast == v.out.prefixLast, "\(v.in)")
        #expect(q.hadithNumber == v.out.number, "\(v.in)")
        #expect(q.matchExpression() == v.match, "\(v.in)")
        #expect(q.matchExpression(column: "title") == v.matchTitle, "\(v.in)")
    }
}

@Test func highlightsMatchTheVectors() {
    for v in SearchVectors.shared.highlight {
        let got = Highlighter.ranges(in: v.text, query: .parse(v.query)).map { [$0.lowerBound, $0.upperBound] }
        #expect(got == v.ranges, "\(v.query) in \(v.text)")
    }
}

@Test func rankingMatchesTheVectors() {
    for v in SearchVectors.shared.rankOrder {
        let ranks = Dictionary(uniqueKeysWithValues: v.ranks.map { (Int($0.key)!, $0.value) })
        let pos = Dictionary(uniqueKeysWithValues: v.dailyPosition.map { (Int($0.key)!, $0.value) })
        #expect(SearchRanking.ordered(ranks, dailyPosition: pos) == v.out)
    }
}

@Test func translationFilterMatchesTheVectors() {
    for v in SearchVectors.shared.translationFilter {
        #expect(v.settings.normalized().requiredTranslation(for: v.language) == v.required)
        let matches = TranslationMatches(v.ranked, available: v.available)
        #expect(matches.ids == v.out)
        #expect(matches.hiddenCount == v.hiddenCount)
    }
}

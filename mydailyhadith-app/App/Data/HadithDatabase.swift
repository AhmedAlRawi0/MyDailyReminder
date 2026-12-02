import Foundation
import HadithCore
import SQLite3

/// The bundled hadith database (SPEC 7.2), opened read-only and immutable. Every text it
/// returns is a source cell from the `hadith_text` or `topic` tables, unchanged.
@MainActor
final class HadithDatabase {
    enum OpenError: Error, CustomStringConvertible {
        case missing, cannotOpen(String)
        var description: String {
            switch self {
            case .missing: "The hadith database is missing from the app."
            case .cannotOpen(let m): "The hadith database could not be opened: \(m)"
            }
        }
    }

    // Opened once and only read; closed in deinit, which cannot be main-actor isolated on iOS 17.
    nonisolated(unsafe) private var db: OpaquePointer?

    init(url: URL) throws {
        guard FileManager.default.fileExists(atPath: url.path) else { throw OpenError.missing }
        // immutable=1: the file never changes, so SQLite takes no locks and writes no journal.
        let uri = url.absoluteString + "?immutable=1"
        guard sqlite3_open_v2(uri, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK else {
            let message = db.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown error"
            sqlite3_close(db)
            throw OpenError.cannotOpen(message)
        }
    }

    static func bundled() throws -> HadithDatabase {
        guard let url = Bundle.main.url(forResource: "hadith", withExtension: "sqlite") else { throw OpenError.missing }
        return try HadithDatabase(url: url)
    }

    deinit { sqlite3_close(db) }

    // MARK: Queries

    func dailyOrder() -> [Int] {
        rows("SELECT hadith_id FROM daily_order ORDER BY position") { int($0, 0) }
    }

    private lazy var englishIDs = translationIDs(column: "has_en")
    private lazy var frenchTranslationIDs = translationIDs(column: "has_fr")

    private func translationIDs(column: String) -> Set<Int> {
        Set(rows("SELECT id FROM hadith WHERE \(column) = 1") { int($0, 0) })
    }

    func frenchIDs() -> Set<Int> { frenchTranslationIDs }

    func translationMatches(_ ordered: [Int], requiring language: ContentLanguage?) -> TranslationMatches {
        switch language {
        case .en: TranslationMatches(ordered, available: englishIDs)
        case .fr: TranslationMatches(ordered, available: frenchTranslationIDs)
        default: TranslationMatches(ordered, available: nil)
        }
    }

    func hadith(id: Int) -> HadithRecord? {
        let head = rows("SELECT grade_class, has_fr FROM hadith WHERE id = ?", [id]) { s in
            (GradeClass(rawValue: text(s, 0) ?? "") ?? .detailed, int(s, 1) == 1)
        }.first
        guard let (gradeClass, hasFrench) = head else { return nil }
        var fields: [ContentLanguage: HadithFields] = [:]
        for (lang, f) in rows("""
            SELECT lang, title, hadith_text, explanation, benefits, grade, takhrij, link
            FROM hadith_text WHERE hadith_id = ?
            """, [id], { s in
                (text(s, 0) ?? "", HadithFields(title: text(s, 1) ?? "", hadithText: text(s, 2) ?? "",
                                                explanation: text(s, 3) ?? "", benefits: text(s, 4) ?? "",
                                                grade: text(s, 5) ?? "", takhrij: text(s, 6) ?? "", link: text(s, 7)))
            }) {
            if let l = ContentLanguage(rawValue: lang) { fields[l] = f }
        }
        return HadithRecord(id: id, gradeClass: gradeClass, hasFrench: hasFrench, fields: fields)
    }

    /// The most specific HadeethEnc topics that list this hadith (a parent topic lists its
    /// subtopics' hadiths too, so parents are left out), with their titles as the source gives them.
    func topics(of hadithID: Int) -> [Topic] {
        rows("""
            SELECT t.id, t.title_ar, t.title_en, t.title_fr FROM topic t
            JOIN hadith_topic ht ON ht.topic_id = t.id AND ht.hadith_id = ?1
            WHERE NOT EXISTS (
              SELECT 1 FROM topic c JOIN hadith_topic hc ON hc.topic_id = c.id AND hc.hadith_id = ?1
              WHERE c.parent_id = t.id)
            ORDER BY t.id
            """, [hadithID]) { s in
            Topic(id: int(s, 0), titles: [.ar: text(s, 1), .en: text(s, 2), .fr: text(s, 3)].compactMapValues { $0 })
        }
    }

    func meta(_ key: String) -> String? {
        rows("SELECT value FROM meta WHERE key = ?", arguments: [.text(key)]) { text($0, 0) }.first ?? nil
    }

    // MARK: Search and topics (SPEC 5.3)

    /// Hadith ids whose index rows in the given languages match an FTS4 expression.
    func searchIDs(_ expression: String, languages: [ContentLanguage]) -> Set<Int> {
        let codes = languages.map { String(Self.languageCode($0)) }.joined(separator: ",")
        return Set(rows("SELECT docid FROM search WHERE search MATCH ? AND docid % 4 IN (\(codes))",
                        arguments: [.text(expression)]) { int($0, 0) / 4 })
    }

    static func languageCode(_ l: ContentLanguage) -> Int {
        switch l { case .ar: 0; case .en: 1; case .fr: 2 }
    }

    func exists(_ id: Int) -> Bool {
        !rows("SELECT 1 FROM hadith WHERE id = ?", [id]) { int($0, 0) }.isEmpty
    }

    func allIDs() -> [Int] { rows("SELECT id FROM hadith ORDER BY id") { int($0, 0) } }

    func ids(gradeClasses: Set<GradeClass>) -> Set<Int> {
        let list = gradeClasses.map { "'\($0.rawValue)'" }.joined(separator: ",")  // enum raw values only
        return Set(rows("SELECT id FROM hadith WHERE grade_class IN (\(list))") { int($0, 0) })
    }

    func ids(collections: Set<HadithCollection>) -> Set<Int> {
        let list = collections.map { "'\($0.rawValue)'" }.joined(separator: ",")  // enum raw values only
        return Set(rows("SELECT hadith_id FROM hadith_collection WHERE collection IN (\(list))") { int($0, 0) })
    }

    /// Hadiths a topic lists; HadeethEnc's lists already include its subtopics' hadiths.
    func ids(topic: Int) -> [Int] {
        rows("SELECT hadith_id FROM hadith_topic WHERE topic_id = ? ORDER BY hadith_id", [topic]) { int($0, 0) }
    }

    func topicTree() -> [TopicNode] {
        rows("""
            SELECT t.id, t.parent_id, t.title_ar, t.title_en, t.title_fr, COUNT(*), SUM(h.has_en), SUM(h.has_fr)
            FROM topic t JOIN hadith_topic ht ON ht.topic_id = t.id JOIN hadith h ON h.id = ht.hadith_id
            GROUP BY t.id ORDER BY t.id
            """) { s in
            TopicNode(topic: Topic(id: int(s, 0), titles: [.ar: text(s, 2), .en: text(s, 3), .fr: text(s, 4)].compactMapValues { $0 }),
                      parentID: sqlite3_column_type(s, 1) == SQLITE_NULL ? nil : int(s, 1), count: int(s, 5),
                      englishCount: int(s, 6), frenchCount: int(s, 7))
        }
    }

    /// Titles, grades and takhrij for result rows, without the long fields.
    func summaries(_ ids: [Int], languages: [ContentLanguage]) -> [Int: HadithSummary] {
        var out: [Int: HadithSummary] = [:]
        let langs = languages.map { "'\($0.rawValue)'" }.joined(separator: ",")
        for chunk in stride(from: 0, to: ids.count, by: 500).map({ Array(ids[$0..<min($0 + 500, ids.count)]) }) {
            let list = chunk.map(String.init).joined(separator: ",")  // integers only
            for (id, lang, f) in rows("""
                SELECT hadith_id, lang, title, grade, takhrij FROM hadith_text
                WHERE hadith_id IN (\(list)) AND lang IN (\(langs))
                """, [], { s in (int(s, 0), text(s, 1) ?? "", SummaryFields(title: text(s, 2) ?? "", grade: text(s, 3) ?? "", takhrij: text(s, 4) ?? "")) }) {
                guard let l = ContentLanguage(rawValue: lang) else { continue }
                out[id, default: HadithSummary(id: id, fields: [:])].fields[l] = f
            }
        }
        return out
    }

    // MARK: SQLite helpers

    enum Argument { case int(Int), text(String) }

    private func rows<T>(_ sql: String, _ args: [Int] = [], _ read: (OpaquePointer) -> T) -> [T] {
        rows(sql, arguments: args.map(Argument.int), read)
    }

    private func rows<T>(_ sql: String, arguments: [Argument], _ read: (OpaquePointer) -> T) -> [T] {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else { return [] }
        defer { sqlite3_finalize(stmt) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (i, a) in arguments.enumerated() {
            switch a {
            case .int(let v): sqlite3_bind_int64(stmt, Int32(i + 1), Int64(v))
            case .text(let v): sqlite3_bind_text(stmt, Int32(i + 1), v, -1, transient)
            }
        }
        var out: [T] = []
        while sqlite3_step(stmt) == SQLITE_ROW { out.append(read(stmt)) }
        return out
    }

    private func int(_ s: OpaquePointer, _ i: Int32) -> Int { Int(sqlite3_column_int64(s, i)) }

    /// Exact UTF-8 bytes of the cell, so embedded characters are never lost.
    private func text(_ s: OpaquePointer, _ i: Int32) -> String? {
        guard sqlite3_column_type(s, i) != SQLITE_NULL, let p = sqlite3_column_text(s, i) else { return nil }
        let count = Int(sqlite3_column_bytes(s, i))
        return String(decoding: UnsafeBufferPointer(start: p, count: count), as: UTF8.self)
    }
}

/// A HadeethEnc topic with its title in each language the source provides.
struct Topic: Identifiable, Equatable {
    let id: Int
    let titles: [ContentLanguage: String]

    /// The title in the interface language; else English; else Arabic (some topics exist only in Arabic).
    func title(for language: ContentLanguage) -> (text: String, language: ContentLanguage)? {
        for l in [language, .en, .ar] {
            if let t = titles[l], DisplayText.hasContent(t) { return (t, l) }
        }
        return nil
    }
}

/// A topic in HadeethEnc's tree, with how many hadiths it lists.
struct TopicNode: Identifiable, Equatable {
    let topic: Topic
    let parentID: Int?
    let count: Int
    let englishCount: Int
    let frenchCount: Int
    var id: Int { topic.id }

    func count(requiring language: ContentLanguage?) -> Int {
        switch language {
        case .en: englishCount
        case .fr: frenchCount
        default: count
        }
    }
}

/// The source's title, grade and takhrij in one language, for a result row.
struct SummaryFields: Equatable {
    let title: String
    let grade: String
    let takhrij: String
}

struct HadithSummary: Identifiable, Equatable {
    let id: Int
    var fields: [ContentLanguage: SummaryFields]

    /// As `HadithRecord.translation(for:)`: none in Arabic, English when French is missing.
    func translation(for interface: ContentLanguage) -> (fields: SummaryFields, language: ContentLanguage, isFallback: Bool)? {
        switch interface {
        case .ar: return nil
        case .en: return fields[.en].map { ($0, .en, false) }
        case .fr:
            if let fr = fields[.fr] { return (fr, .fr, false) }
            return fields[.en].map { ($0, .en, true) }
        }
    }
}

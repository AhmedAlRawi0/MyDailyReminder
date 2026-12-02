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

    func frenchIDs() -> Set<Int> {
        Set(rows("SELECT id FROM hadith WHERE has_fr = 1") { int($0, 0) })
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

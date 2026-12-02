import CoreText
import CryptoKit
import Foundation
import HadithCore
import SQLite3

// Builds the read-only database both apps ship (SPEC 7.2). Display tables hold source
// cells unchanged; the search index holds normalised text and is never displayed.

@MainActor func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("build-db: \(message)\n".utf8))
    exit(1)
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
@MainActor func path(_ p: String) -> URL { root.appendingPathComponent(p) }
@MainActor func readJSON<T: Decodable>(_ type: T.Type, _ p: String) -> T {
    do { return try JSONDecoder().decode(T.self, from: Data(contentsOf: path(p))) }
    catch { fail("cannot read \(p): \(error)") }
}
guard FileManager.default.fileExists(atPath: path("data/build/hadiths.json").path) else {
    fail("run from mydailyhadith-app/ after scripts/data/convert.py")
}

// MARK: Inputs

let source = readJSON(SourceFile.self, "data/build/hadiths.json")
let grades: GradeClassTable
do { grades = try GradeClassTable(json: Data(contentsOf: path("data/grade-classes.json"))) }
catch { fail("cannot read data/grade-classes.json: \(error)") }

struct Category: Decodable { let id: String; let title: String; let parent_id: String? }
let categories = Dictionary(uniqueKeysWithValues: ["ar", "en", "fr"].map {
    ($0, readJSON([Category].self, "data/topics/categories.\($0).json"))
})
let membership = readJSON([String: [Int]].self, "data/topics/membership.json")
struct DailyPool: Decodable { let topicRoots: [Int] }
let poolRoots = readJSON(DailyPool.self, "data/daily-pool.json").topicRoots

let ids = Set(source.hadiths.map(\.id))
var gradeClassOf: [Int: GradeClass] = [:]
for h in source.hadiths {
    do { gradeClassOf[h.id] = try grades.gradeClass(of: h.ar.grade) }
    catch { fail("hadith \(h.id): \(error)") }
}

// MARK: Topics and the daily pool

var children: [Int: [Int]] = [:]
for c in categories["ar"]! {
    if let p = c.parent_id, let pid = Int(p), let cid = Int(c.id) { children[pid, default: []].append(cid) }
}
@MainActor func subtree(_ id: Int) -> [Int] { [id] + (children[id] ?? []).flatMap(subtree) }
var pool = Set<Int>()
for r in poolRoots { for t in subtree(r) { pool.formUnion(membership[String(t)] ?? []) } }
pool.formIntersection(source.hadiths.lazy.filter { $0.en != nil }.map(\.id))
guard !pool.isEmpty else { fail("daily pool is empty") }

struct OrderFile: Codable { var note: String; var order: [Int] }
let orderPath = "data/daily-order.json"
let previous = (try? JSONDecoder().decode(OrderFile.self, from: Data(contentsOf: path(orderPath))))?.order ?? []
let order = DailyOrder.updated(existing: previous, pool: pool)
do {
    let file = OrderFile(note: "The daily hadith order (SPEC 5.1). Maintained by tools/build-db: existing entries keep their place, new ones are appended. Do not edit by hand.", order: order)
    let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
    try enc.encode(file).write(to: path(orderPath), options: .atomic)
} catch { fail("cannot write \(orderPath): \(error)") }

// MARK: Database

let dbURL = path("data/build/hadith.sqlite")
try? FileManager.default.removeItem(at: dbURL)
var db: OpaquePointer?
guard sqlite3_open_v2(dbURL.path, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil) == SQLITE_OK else { fail("cannot create database") }
let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

@MainActor func exec(_ sql: String) {
    var err: UnsafeMutablePointer<CChar>?
    if sqlite3_exec(db, sql, nil, nil, &err) != SQLITE_OK { fail("sql: \(String(cString: err!)) in \(sql.prefix(80))") }
}
@MainActor func insert(_ sql: String, _ rows: [[Any?]]) {
    var stmt: OpaquePointer?
    guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { fail("prepare: \(String(cString: sqlite3_errmsg(db)))") }
    defer { sqlite3_finalize(stmt) }
    for row in rows {
        sqlite3_reset(stmt)
        for (i, v) in row.enumerated() {
            let n = Int32(i + 1)
            switch v {
            case let s as String: sqlite3_bind_text(stmt, n, s, -1, transient)
            case let x as Int: sqlite3_bind_int64(stmt, n, Int64(x))
            case nil: sqlite3_bind_null(stmt, n)
            default: fail("unsupported value \(String(describing: v))")
            }
        }
        if sqlite3_step(stmt) != SQLITE_DONE { fail("insert: \(String(cString: sqlite3_errmsg(db)))") }
    }
}

exec("""
PRAGMA journal_mode = OFF;
PRAGMA page_size = 4096;
BEGIN;
CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE hadith(id INTEGER PRIMARY KEY, grade_class TEXT NOT NULL, has_en INTEGER NOT NULL, has_fr INTEGER NOT NULL);
CREATE TABLE hadith_text(
  hadith_id INTEGER NOT NULL, lang TEXT NOT NULL,
  title TEXT NOT NULL, hadith_text TEXT NOT NULL, explanation TEXT NOT NULL, benefits TEXT NOT NULL,
  grade TEXT NOT NULL, takhrij TEXT NOT NULL, link TEXT,
  UNIQUE (hadith_id, lang));
CREATE TABLE hadith_collection(hadith_id INTEGER NOT NULL, collection TEXT NOT NULL, PRIMARY KEY (collection, hadith_id)) WITHOUT ROWID;
CREATE TABLE topic(id INTEGER PRIMARY KEY, parent_id INTEGER, title_ar TEXT, title_en TEXT, title_fr TEXT);
CREATE TABLE hadith_topic(topic_id INTEGER NOT NULL, hadith_id INTEGER NOT NULL, PRIMARY KEY (topic_id, hadith_id)) WITHOUT ROWID;
CREATE INDEX hadith_topic_by_hadith ON hadith_topic(hadith_id);
CREATE TABLE daily_order(position INTEGER PRIMARY KEY, hadith_id INTEGER NOT NULL);
-- Contentless: the index finds docids (hadith_id * 4 + language: ar 0, en 1, fr 2); text is read from hadith_text.
CREATE VIRTUAL TABLE search USING fts4(content="", title, body, notes, takhrij, tokenize=simple);
""")

let languages: [(code: String, index: Int)] = [("ar", 0), ("en", 1), ("fr", 2)]
@MainActor func fields(_ h: SourceHadith, _ lang: String) -> HadithFields? {
    switch lang { case "ar": h.ar; case "en": h.en; default: h.fr }
}

insert("INSERT INTO hadith VALUES (?,?,?,?)", source.hadiths.map {
    [$0.id, gradeClassOf[$0.id]!.rawValue, $0.en == nil ? 0 : 1, $0.fr == nil ? 0 : 1]
})
var textRows: [[Any?]] = [], searchRows: [[Any?]] = [], collectionRows: [[Any?]] = []
for h in source.hadiths {
    for (lang, li) in languages {
        guard let f = fields(h, lang) else { continue }
        textRows.append([h.id, lang, f.title, f.hadithText, f.explanation, f.benefits, f.grade, f.takhrij, f.link])
        searchRows.append([h.id * 4 + li, TextNormalizer.normalize(f.title), TextNormalizer.normalize(f.hadithText),
                           TextNormalizer.normalize(f.explanation + "\n" + f.benefits), TextNormalizer.normalize(f.takhrij)])
    }
    for c in HadithCollection.detect(takhrijAr: h.ar.takhrij) { collectionRows.append([h.id, c.rawValue]) }
}
insert("INSERT INTO hadith_text VALUES (?,?,?,?,?,?,?,?,?)", textRows)
insert("INSERT INTO search(docid, title, body, notes, takhrij) VALUES (?,?,?,?,?)", searchRows)
insert("INSERT INTO hadith_collection VALUES (?,?)", collectionRows)

let titles = categories.mapValues { Dictionary(uniqueKeysWithValues: $0.map { ($0.id, $0.title) }) }
var topicRows: [[Any?]] = [], topicLinks: [[Any?]] = []
for c in categories["ar"]! {
    let members = Set(membership[c.id] ?? []).intersection(ids)
    guard !members.isEmpty, let cid = Int(c.id) else { continue }
    topicRows.append([cid, c.parent_id.flatMap { Int($0) }, titles["ar"]![c.id], titles["en"]![c.id], titles["fr"]![c.id]])
    topicLinks += members.sorted().map { [cid, $0] }
}
insert("INSERT INTO topic VALUES (?,?,?,?,?)", topicRows)
insert("INSERT INTO hadith_topic VALUES (?,?)", topicLinks)
insert("INSERT INTO daily_order VALUES (?,?)", order.enumerated().map { [$0.offset, $0.element] })

var metaRows: [[Any?]] = [["schema", "2"]]
for (lang, m) in source.sources.sorted(by: { $0.key < $1.key }) {
    metaRows.append(["source.\(lang).version", m.version])
    metaRows.append(["source.\(lang).updated", m.updated])
    metaRows.append(["source.\(lang).header", m.header])
}
insert("INSERT INTO meta VALUES (?,?)", metaRows)
exec("INSERT INTO search(search) VALUES('optimize'); COMMIT; VACUUM;")
sqlite3_close(db)

// MARK: Widget pools (SPEC 5.6)

// Measure each title with the bundled fonts, at the widths and line limits in HadithCore's
// WidgetLayout. A hadith enters a size's pool only when its titles and grade fit whole.
for name in ["Amiri-Regular", "Literata-12pt-Medium", "ReadexPro-Regular"] {
    let url = path("App/Fonts/\(name).ttf")
    var error: Unmanaged<CFError>?
    if !CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) {
        let e = error?.takeRetainedValue()
        if (e.map { CFErrorGetCode($0) } ?? 0) != CTFontManagerError.alreadyRegistered.rawValue { fail("cannot load font \(name)") }
    }
}

var fontCache: [String: CTFont] = [:]
@MainActor func lineCount(_ text: String, _ spec: WidgetTextSpec, width: Double) -> Int {
    let key = "\(spec.font)@\(spec.size)"
    let font = fontCache[key] ?? {
        let f = spec.font == "system" ? CTFontCreateUIFontForLanguage(.system, spec.size, nil)!
                                      : CTFontCreateWithName(spec.font as CFString, spec.size, nil)
        if spec.font != "system", CTFontCopyPostScriptName(f) as String != spec.font { fail("font \(spec.font) is not available") }
        fontCache[key] = f
        return f
    }()
    let attributed = NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
    let framesetter = CTFramesetterCreateWithAttributedString(attributed)
    let rect = CGRect(x: 0, y: 0, width: width - WidgetLayout.measuringMargin, height: 100_000)
    let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: 0), CGPath(rect: rect, transform: nil), nil)
    return (CTFrameGetLines(frame) as? [CTLine])?.count ?? Int.max
}

struct PoolEntry: Codable { let id: Int; let takhrij: Bool }
struct LanguagePools: Codable { let order: [Int]; let pools: [String: [PoolEntry]] }
struct WidgetRecord: Codable { let title: String; let grade: String; let takhrij: String; let link: String? }
struct WidgetPoolFile: Codable {
    let note: String
    let sources: [String: String]
    let languages: [String: LanguagePools]
    let records: [String: [String: WidgetRecord]]
}

let byID = Dictionary(uniqueKeysWithValues: source.hadiths.map { ($0.id, $0) })
var languagePools: [String: LanguagePools] = [:]
var poolSummary: [String] = []
for language in ContentLanguage.allCases {
    let langOrder = order.filter { language != .fr || byID[$0]?.fr != nil }
    var pools: [String: [PoolEntry]] = [:]
    let iOS = WidgetKind.allCases.map { ($0.rawValue, WidgetLayout.layout($0, interface: language)) }
    for (name, layout) in iOS + WidgetLayout.androidLayouts(interface: language) {
        var entries: [PoolEntry] = []
        for id in langOrder {
            let h = byID[id]!
            guard let shown = fields(h, language.rawValue) else { continue }
            if let spec = layout.arabic, lineCount(h.ar.title, spec, width: layout.width) > spec.maxLines { continue }
            if let spec = layout.translation, lineCount(shown.title, spec, width: layout.width) > spec.maxLines { continue }
            var withTakhrij = false
            if let spec = layout.footer {
                let footerWidth = layout.width - WidgetLayout.footerInset
                let grade = DisplayText.unwrapped(shown.grade)
                guard DisplayText.hasContent(grade), lineCount(grade, spec, width: footerWidth) <= spec.maxLines else { continue }
                let full = grade + WidgetLayout.footerSeparator + DisplayText.unwrapped(shown.takhrij)
                withTakhrij = DisplayText.hasContent(shown.takhrij) && lineCount(full, spec, width: footerWidth) <= spec.maxLines
            }
            entries.append(PoolEntry(id: id, takhrij: withTakhrij))
        }
        guard !entries.isEmpty else { fail("widget pool \(language.rawValue)/\(name) is empty") }
        pools[name] = entries
        poolSummary.append("\(language.rawValue)/\(name) \(entries.count)")
    }
    languagePools[language.rawValue] = LanguagePools(order: langOrder, pools: pools)
}
var widgetRecords: [String: [String: WidgetRecord]] = [:]
for id in order {
    let h = byID[id]!
    var r: [String: WidgetRecord] = [:]
    for (lang, _) in languages {
        if let f = fields(h, lang) { r[lang] = WidgetRecord(title: f.title, grade: f.grade, takhrij: f.takhrij, link: f.link) }
    }
    widgetRecords[String(id)] = r
}
do {
    let file = WidgetPoolFile(
        note: "Generated by tools/build-db for the widgets (SPEC 5.6). Records are source cells, unchanged.",
        sources: source.sources.mapValues(\.version), languages: languagePools, records: widgetRecords)
    let enc = JSONEncoder(); enc.outputFormatting = [.sortedKeys]
    try enc.encode(file).write(to: path("data/build/widget-pool.json"), options: .atomic)
} catch { fail("cannot write widget-pool.json: \(error)") }
print("widget pools: " + poolSummary.joined(separator: ", "))

// MARK: Manifest

@MainActor func digest(_ lang: String) -> String {
    var hasher = SHA256()
    for h in source.hadiths.sorted(by: { $0.id < $1.id }) {
        guard let f = fields(h, lang) else { continue }
        let record = [String(h.id), f.title, f.hadithText, f.explanation, f.benefits, f.grade, f.takhrij, f.link ?? ""]
            .joined(separator: "\u{1F}") + "\u{1E}"
        hasher.update(data: Data(record.utf8))
    }
    return hasher.finalize().map { String(format: "%02x", $0) }.joined()
}
let size = (try? FileManager.default.attributesOfItem(atPath: dbURL.path)[.size] as? Int) ?? 0
let frCount = source.hadiths.filter { $0.fr != nil }.count
let poolFr = order.filter { id in source.hadiths.first { $0.id == id }?.fr != nil }.count
let manifest: [String: Any] = [
    "sources": source.sources.mapValues { ["file": $0.file, "version": $0.version, "updated": $0.updated] },
    "counts": ["hadiths": source.hadiths.count, "french": frCount, "topics": topicRows.count,
               "dailyPool": ["ar": order.count, "en": order.count, "fr": poolFr],
               "gradeClasses": Dictionary(grouping: gradeClassOf.values, by: \.rawValue).mapValues(\.count)],
    "sha256": ["ar": digest("ar"), "en": digest("en"), "fr": digest("fr")],
    "databaseBytes": size,
    "databaseSHA256": SHA256.hash(data: try Data(contentsOf: dbURL, options: .mappedIfSafe))
        .map { String(format: "%02x", $0) }.joined(),
]
do {
    let data = try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys])
    try data.write(to: path("data/build/MANIFEST.json"), options: .atomic)
} catch { fail("cannot write MANIFEST.json: \(error)") }
print("hadith.sqlite: \(source.hadiths.count) hadiths, \(frCount) French, \(topicRows.count) topics, daily pool \(order.count) (fr \(poolFr)), \(size / 1_000_000) MB")

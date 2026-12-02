import Foundation
import HadithCore

/// What a widget shows: source cells from data/build/widget-pool.json, unchanged.
struct WidgetContent: Equatable, Sendable {
    let id: Int
    let kind: WidgetKind
    let language: ContentLanguage
    let arabicTitle: String?
    let title: String?
    /// Grade, and " · takhrij" when the whole line fits (SPEC 5.6); nil where the layout has no footer.
    let footer: String?
}

/// Reads the widget pools bundled with the widget (it never opens the database, CLAUDE.md rule 7).
final class WidgetPoolStore: Sendable {
    private struct Entry: Decodable { let id: Int; let takhrij: Bool }
    private struct Language: Decodable { let order: [Int]; let pools: [String: [Entry]] }
    private struct Record: Decodable { let title: String; let grade: String; let takhrij: String; let link: String? }
    private struct File: Decodable { let languages: [String: Language]; let records: [String: [String: Record]] }

    private let file: File

    private init(file: File) { self.file = file }

    static let bundled: WidgetPoolStore? = {
        guard let url = Bundle.main.url(forResource: "widget-pool", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data) else { return nil }
        return WidgetPoolStore(file: file)
    }()

    func content(kind: WidgetKind, language: ContentLanguage, dayNumber: Int) -> WidgetContent? {
        guard let lang = file.languages[language.rawValue], let entries = lang.pools[kind.rawValue] else { return nil }
        let pick = WidgetPick(daily: DailyPick(order: lang.order, available: { _ in true }), fitting: entries.map(\.id))
        guard let id = pick.hadithID(dayNumber: dayNumber) else { return nil }
        return content(id: id, kind: kind, language: language, withTakhrij: entries.first { $0.id == id }?.takhrij ?? false)
    }

    /// Every entry of a pool, for the debug gallery and the fit tests.
    func pool(kind: WidgetKind, language: ContentLanguage) -> [WidgetContent] {
        (file.languages[language.rawValue]?.pools[kind.rawValue] ?? []).compactMap {
            content(id: $0.id, kind: kind, language: language, withTakhrij: $0.takhrij)
        }
    }

    private func content(id: Int, kind: WidgetKind, language: ContentLanguage, withTakhrij: Bool) -> WidgetContent? {
        guard let records = file.records[String(id)], let shown = records[language.rawValue] else { return nil }
        let layout = WidgetLayout.layout(kind, interface: language)
        var footer: String?
        if layout.footer != nil {
            footer = DisplayText.unwrapped(shown.grade)
            if withTakhrij { footer! += WidgetLayout.footerSeparator + DisplayText.unwrapped(shown.takhrij) }
        }
        return WidgetContent(id: id, kind: kind, language: language,
                             arabicTitle: layout.arabic != nil ? records["ar"]?.title : nil,
                             title: layout.translation != nil ? shown.title : nil,
                             footer: footer)
    }
}

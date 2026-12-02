import HadithCore
import SwiftUI

/// One hadith in a list (DESIGN.md 7, ResultRow): the dara, its title with matches tinted, the Arabic
/// title, and the source line. Titles are shown whole and wrap; nothing is cut.
struct ResultRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.selectedLibraryHadith) private var selectedHadith
    let summary: HadithSummary
    var query: SearchQuery?
    var isNumberHit = false

    var body: some View {
        let selected = selectedHadith == summary.id
        let translation = summary.translation(for: model.interfaceLanguage)
        let arabic = summary.fields[.ar]
        let source = translation?.fields ?? arabic
        VStack(alignment: .leading, spacing: MDHSpacing.space2) {
            HStack(alignment: .firstTextBaseline, spacing: MDHSpacing.space2) {
                DaraMark(size: .small).alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
                if let translation {
                    Text(AttributedString.highlighted(translation.fields.title, language: translation.language, query: query))
                        .mdhText(.hadithCompact)
                        .foregroundStyle(MDHColor.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else if let arabic {
                    arabicTitle(arabic.title)
                }
            }
            if translation == nil { NoTranslationNote() }
            if translation?.isFallback == true { TranslationFallbackNote(compact: true) }
            if translation != nil, model.showsArabic, let arabic {
                arabicTitle(arabic.title)
            }
            if let source {
                SourceLine(grade: source.grade, takhrij: source.takhrij, language: translation?.language ?? .ar)
            }
            if isNumberHit {
                Text("HadeethEnc no. \(summary.id, format: .number.grouping(.never))")
                    .mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
            }
        }
        .padding(MDHSpacing.space4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MDHColor.surface, in: RoundedRectangle(cornerRadius: MDHRadius.radiusMd, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: MDHRadius.radiusMd, style: .continuous).strokeBorder(selected ? MDHColor.lapis : MDHColor.hairline))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func arabicTitle(_ title: String) -> some View {
        Text(AttributedString.highlighted(title, language: .ar, query: query))
            .mdhText(.hadithArCompact, latinTracking: false)
            .foregroundStyle(MDHColor.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, .rightToLeft)
    }
}

import HadithCore
import SwiftUI

/// The Today card (DESIGN.md 7, HadithCard): the dara and date, the Arabic, the translation, the source.
/// The text is always shown whole; the card grows and the screen scrolls. Actions sit below a hairline.
struct HadithCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var textSize
    let record: HadithRecord
    let date: Date
    let isToday: Bool
    /// Where tapping the text goes: the reader.
    let route: AppRoute

    var body: some View {
        VStack(alignment: .leading, spacing: MDHSpacing.space4) {
            NavigationLink(value: route) { content }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Opens the hadith with its explanation"))
            Rectangle().fill(MDHColor.hairline).frame(height: 1).accessibilityHidden(true)
            HadithActions(record: record)
        }
        .padding(MDHSpacing.space5)
        .background(MDHColor.surface, in: RoundedRectangle(cornerRadius: MDHRadius.radiusLg, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: MDHRadius.radiusLg, style: .continuous).strokeBorder(MDHColor.hairline))
        .transition(.opacity)
        .id(record.id)
    }

    private var content: some View {
        let translation = record.translation(for: model.interfaceLanguage)
        return VStack(alignment: .leading, spacing: MDHSpacing.space5) {
            HStack(spacing: MDHSpacing.space2) {
                DaraMark()
                Text(date, format: .dateTime.weekday(.wide).day().month(.wide))
                    .mdhText(.caption)
                    .foregroundStyle(MDHColor.inkMuted)
            }
            if translation == nil { NoTranslationNote() }
            ReadingColumns(allowsSpread: !textSize.isAccessibilitySize) {
                if record.showsArabic(for: model.interfaceLanguage, preference: model.showsArabic), let arabic = record.arabic {
                    ArabicText(arabic.hadithText, style: .hadithAr)
                }
                if let translation {
                    SourceText(translation.fields.hadithText, language: translation.language)
                        .mdhText(.hadith)
                        .foregroundStyle(MDHColor.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if let fields = translation?.fields ?? record.arabic {
                SourceLine(fields: fields, language: translation?.language ?? .ar)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

import HadithCore
import SwiftUI

/// The Today card (DESIGN.md 7, HadithCard): the dara and date, the Arabic, the translation, the source.
/// The text is always shown whole; the card grows and the screen scrolls.
struct HadithCard: View {
    @Environment(AppModel.self) private var model
    let record: HadithRecord
    let date: Date
    let isToday: Bool

    var body: some View {
        let translation = record.translation(for: model.interfaceLanguage)
        VStack(alignment: .leading, spacing: MDHSpacing.space5) {
            HStack(spacing: MDHSpacing.space2) {
                DaraMark()
                Text(date, format: .dateTime.weekday(.wide).day().month(.wide))
                    .mdhText(.caption)
                    .foregroundStyle(MDHColor.inkMuted)
            }
            if model.showsArabic, let arabic = record.arabic {
                ArabicText(arabic.hadithText, style: .hadithAr)
            }
            if let translation {
                SourceText(translation.fields.hadithText, language: translation.language)
                    .mdhText(.hadith)
                    .foregroundStyle(MDHColor.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let fields = translation?.fields ?? record.arabic {
                SourceLine(fields: fields, language: translation?.language ?? .ar)
            }
        }
        .padding(MDHSpacing.space5)
        .background(MDHColor.surface, in: RoundedRectangle(cornerRadius: MDHRadius.radiusLg, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: MDHRadius.radiusLg, style: .continuous).strokeBorder(MDHColor.hairline))
        .accessibilityElement(children: .combine)
        .transition(.opacity)
        .id(record.id)
    }
}

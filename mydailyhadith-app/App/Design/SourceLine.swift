import HadithCore
import SwiftUI

/// Grade badge and takhrij, as the source words them (DESIGN.md 7, SourceLine). The only change is
/// dropping square brackets that wrap the whole field. A long or multi-line grade becomes a note.
struct SourceLine: View {
    let gradeField: String
    let takhrijField: String
    let language: ContentLanguage

    init(grade: String, takhrij: String, language: ContentLanguage) {
        gradeField = grade
        takhrijField = takhrij
        self.language = language
    }

    init(fields: HadithFields, language: ContentLanguage) {
        self.init(grade: fields.grade, takhrij: fields.takhrij, language: language)
    }

    var body: some View {
        let grade = DisplayText.unwrapped(gradeField)
        let takhrij = DisplayText.unwrapped(takhrijField)
        let long = DisplayText.isLongGrade(gradeField)
        VStack(alignment: .leading, spacing: MDHSpacing.space2) {
            FlowLayout(spacing: MDHSpacing.space2) {
                if !long, DisplayText.hasContent(grade) {
                    SourceText(grade, language: language)
                        .mdhText(.label, latinTracking: false)
                        .foregroundStyle(MDHColor.lapis)
                        .padding(.horizontal, MDHSpacing.space2)
                        .padding(.vertical, 2)
                        .background(MDHColor.lapisTint, in: RoundedRectangle(cornerRadius: MDHRadius.radiusSm))
                }
                if DisplayText.hasContent(takhrij) {
                    SourceText(takhrij, language: language)
                        .mdhText(.caption)
                        .foregroundStyle(MDHColor.inkMuted)
                }
            }
            if long {
                SourceText(grade, language: language)
                    .mdhText(.caption)
                    .foregroundStyle(MDHColor.inkMuted)
            }
        }
        .environment(\.layoutDirection, language == .ar ? .rightToLeft : .leftToRight)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Where the source has no French translation, the English one is shown under this note (SPEC 5.9).
struct TranslationFallbackNote: View {
    var compact = false

    var body: some View {
        if compact {
            Text("English translation").mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
        } else {
            VStack(alignment: .leading, spacing: MDHSpacing.space1) {
                Text("English translation").mdhText(.label).foregroundStyle(MDHColor.inkMuted)
                Text("The source has no French translation of this hadith yet.").mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
            }
        }
    }
}

/// A note about availability, outside the source text.
struct NoTranslationNote: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.interfaceLanguage != .ar {
            Text("The source has no translation of this hadith yet.")
                .mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
        }
    }
}

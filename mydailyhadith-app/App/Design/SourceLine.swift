import HadithCore
import SwiftUI

/// Grade badge and takhrij, as the source words them (DESIGN.md 7, SourceLine). The only change is
/// dropping square brackets that wrap the whole field. A long or multi-line grade becomes a note.
struct SourceLine: View {
    let fields: HadithFields
    let language: ContentLanguage

    var body: some View {
        let grade = DisplayText.unwrapped(fields.grade)
        let takhrij = DisplayText.unwrapped(fields.takhrij)
        let long = DisplayText.isLongGrade(fields.grade)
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

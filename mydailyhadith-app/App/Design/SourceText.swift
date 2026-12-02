import HadithCore
import SwiftUI

/// Source text, verbatim, tagged with its language so VoiceOver reads it in the right voice.
struct SourceText: View {
    let text: String
    let language: ContentLanguage

    init(_ text: String, language: ContentLanguage) {
        self.text = text
        self.language = language
    }

    var body: some View {
        var attributed = AttributedString(text)
        attributed.languageIdentifier = language.rawValue
        return Text(attributed)
    }
}

/// Arabic source text: right to left and right-aligned in every interface, no letter spacing (DESIGN.md 5, 6).
struct ArabicText: View {
    let text: String
    let style: MDHTextStyle
    let scale: Double

    init(_ text: String, style: MDHTextStyle, scale: Double = 1) {
        self.text = text
        self.style = style
        self.scale = scale
    }

    var body: some View {
        SourceText(text, language: .ar)
            .mdhText(style, scale: scale, latinTracking: false)
            .foregroundStyle(MDHColor.ink)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, .rightToLeft)
    }
}

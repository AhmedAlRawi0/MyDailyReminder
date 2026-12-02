import HadithCore
import SwiftUI

extension AttributedString {
    /// Source text, tagged with its language, with the query's matches tinted `gold-tint`
    /// (DESIGN.md 2: the only styling a hadith's text may receive). The characters are unchanged.
    static func highlighted(_ text: String, language: ContentLanguage, query: SearchQuery?) -> AttributedString {
        var attributed = AttributedString(text)
        attributed.languageIdentifier = language.rawValue
        guard let query, !query.isEmpty else { return attributed }
        let scalars = attributed.unicodeScalars
        for r in Highlighter.ranges(in: text, query: query) {
            let start = scalars.index(scalars.startIndex, offsetBy: r.lowerBound)
            let end = scalars.index(scalars.startIndex, offsetBy: r.upperBound)
            attributed[start..<end].backgroundColor = MDHColor.goldTint
        }
        return attributed
    }
}

import SwiftUI
import UIKit

/// A text style from design/tokens.json: a bundled face at a size and line height,
/// scaled along a Dynamic Type curve. Values live in the generated Tokens.swift.
struct MDHTextStyle: Sendable {
    let fontName: String
    let size: CGFloat
    let lineHeight: CGFloat
    let trackingEm: CGFloat
    let relativeTo: Font.TextStyle

    var uiTextStyle: UIFont.TextStyle {
        switch relativeTo {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }
}

private struct MDHTextModifier: ViewModifier {
    let style: MDHTextStyle
    let scale: CGFloat
    let latinTracking: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale

    func body(content: Content) -> some View {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        let pointSize = UIFontMetrics(forTextStyle: style.uiTextStyle)
            .scaledValue(for: style.size * scale, compatibleWith: traits)
        let natural = UIFont(name: style.fontName, size: pointSize)?.lineHeight ?? pointSize * 1.2
        let target = style.lineHeight / style.size * pointSize
        return content
            .font(.custom(style.fontName, fixedSize: pointSize))
            .lineSpacing(max(0, target - natural))
            // No letter spacing on Arabic (DESIGN.md 5): it breaks the joins between letters.
            .tracking(latinTracking && locale.language.languageCode?.identifier != "ar" ? style.trackingEm * pointSize : 0)
    }
}

extension View {
    /// Applies a design-system text style. `scale` is the reader's text-size setting (hadith faces only).
    /// Letter spacing applies to Latin text only (DESIGN.md 5); pass `latinTracking: false` for Arabic.
    func mdhText(_ style: MDHTextStyle, scale: CGFloat = 1, latinTracking: Bool = true) -> some View {
        modifier(MDHTextModifier(style: style, scale: scale, latinTracking: latinTracking))
    }
}

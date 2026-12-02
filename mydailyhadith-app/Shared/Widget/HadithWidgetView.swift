import HadithCore
import SwiftUI

/// A widget (DESIGN.md 7, Widget): the card without the card. Text is set at fixed sizes, because
/// each size only receives hadiths measured to fit it whole (SPEC 5.6); nothing is cut.
struct HadithWidgetView: View {
    let content: WidgetContent

    var body: some View {
        Group {
            if content.kind == .rectangular { lockScreen } else { home }
        }
        .dynamicTypeSize(.large)  // the sizes the pools were measured at
        .accessibilityElement(children: .combine)
    }

    private var layout: WidgetLayout { WidgetLayout.layout(content.kind, interface: content.language) }

    private var home: some View {
        VStack(alignment: .leading, spacing: MDHSpacing.space2) {
            if content.kind == .small {
                HStack(spacing: MDHSpacing.space2) {
                    DaraMark(size: .small)
                    Rectangle().fill(MDHColor.gold).frame(height: 1).opacity(0.6).accessibilityHidden(true)
                }
            }
            if let arabic = content.arabicTitle, let spec = layout.arabic {
                ArabicText(arabic, style: style(for: spec))
                    .lineLimit(spec.maxLines)
                    .minimumScaleFactor(0.85)
            }
            if let title = content.title, let spec = layout.translation {
                SourceText(title, language: content.language)
                    .mdhText(style(for: spec))
                    .foregroundStyle(MDHColor.ink)
                    .lineLimit(spec.maxLines)
                    .minimumScaleFactor(0.85)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Spacer(minLength: 0)
            if let footer = content.footer, let spec = layout.footer {
                HStack(alignment: .firstTextBaseline, spacing: MDHSpacing.space2) {
                    DaraMark(size: .small).alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 }
                    SourceText(footer, language: content.language)
                        .mdhText(.caption, latinTracking: false)
                        .foregroundStyle(MDHColor.inkMuted)
                        .lineLimit(spec.maxLines)
                        .minimumScaleFactor(0.85)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var lockScreen: some View {
        let text = content.title ?? content.arabicTitle ?? ""
        return SourceText(text, language: content.title == nil ? .ar : content.language)
            .font(.system(size: layout.translation?.size ?? layout.arabic?.size ?? 13))
            .lineLimit((layout.translation ?? layout.arabic)?.maxLines ?? 4)
            .minimumScaleFactor(0.85)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    /// The design-system style matching a layout's text spec (AppTests checks they agree).
    private func style(for spec: WidgetTextSpec) -> MDHTextStyle {
        Self.style(for: spec)
    }

    static func style(for spec: WidgetTextSpec) -> MDHTextStyle {
        let all: [MDHTextStyle] = [.widgetTitleSm, .widgetTitle, .widgetTitleAr, .hadithArCompact, .hadithCompact, .caption]
        return all.first { $0.fontName == spec.font && Double($0.size) == spec.size } ?? .caption
    }
}

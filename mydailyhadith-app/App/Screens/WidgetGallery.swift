#if DEBUG
import HadithCore
import SwiftUI

/// Debug builds only (`-MDHWidgetGallery YES`, optionally `-MDHGalleryLanguage ar|fr`): each widget
/// size at iPhone SE dimensions, showing the hadith with the longest titles in its pool, to check
/// by eye that the worst case fits whole.
struct WidgetGallery: View {
    let language: ContentLanguage

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MDHSpacing.space5) {
                ForEach(WidgetKind.allCases, id: \.self) { kind in
                    if let content = worstCase(kind) {
                        let size = Self.size(kind)
                        VStack(alignment: .leading, spacing: MDHSpacing.space1) {
                            Text(verbatim: "\(kind.rawValue) · \(content.id)").font(.caption2).foregroundStyle(.secondary)
                            HadithWidgetView(content: content)
                                .padding(kind == .rectangular ? 0 : 16)
                                .frame(width: size.width, height: size.height)
                                .background(kind == .rectangular ? Color.black.opacity(0.08) : MDHColor.paper,
                                            in: RoundedRectangle(cornerRadius: kind == .rectangular ? 8 : 22))
                                .overlay(RoundedRectangle(cornerRadius: kind == .rectangular ? 8 : 22).strokeBorder(MDHColor.hairline))
                        }
                    }
                }
            }
            .padding(MDHSpacing.space4)
            .environment(\.layoutDirection, language == .ar ? .rightToLeft : .leftToRight)
        }
        .background(Color.gray.opacity(0.15))
    }

    static func size(_ kind: WidgetKind) -> CGSize {
        switch kind {
        case .small: CGSize(width: 148, height: 148)
        case .medium: CGSize(width: 321, height: 148)
        case .large: CGSize(width: 321, height: 324)
        case .rectangular: CGSize(width: 157, height: 72)
        }
    }

    private func worstCase(_ kind: WidgetKind) -> WidgetContent? {
        WidgetPoolStore.bundled?.pool(kind: kind, language: language).max { a, b in
            weight(a) < weight(b)
        }
    }

    private func weight(_ c: WidgetContent) -> Int {
        (c.title?.unicodeScalars.count ?? 0) + (c.arabicTitle?.unicodeScalars.count ?? 0) + (c.footer?.unicodeScalars.count ?? 0)
    }
}
#endif

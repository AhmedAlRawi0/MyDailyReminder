import Foundation
import HadithCore
import Testing
import UIKit
@testable import MyDailyHadith

/// Every hadith in every widget pool fits its widget whole when laid out by the phone's own text
/// system (SPEC 5.6), at the full width: no safety margin, unlike the data build's measuring.
@MainActor
struct WidgetFitTests {
    @Test func everyPooledTitleFitsOnThePhone() throws {
        let store = try #require(WidgetPoolStore.bundled)
        var checked = 0
        for language in ContentLanguage.allCases {
            for kind in WidgetKind.allCases {
                let layout = WidgetLayout.layout(kind, interface: language)
                let pool = store.pool(kind: kind, language: language)
                #expect(!pool.isEmpty, "\(language)/\(kind) is empty")
                for c in pool {
                    if let t = c.arabicTitle, let spec = layout.arabic {
                        #expect(lines(t, spec, width: layout.width) <= spec.maxLines, "\(c.id) \(language)/\(kind) Arabic")
                    }
                    if let t = c.title, let spec = layout.translation {
                        #expect(lines(t, spec, width: layout.width) <= spec.maxLines, "\(c.id) \(language)/\(kind) title")
                    }
                    if let f = c.footer, let spec = layout.footer {
                        #expect(lines(f, spec, width: layout.width - WidgetLayout.footerInset) <= spec.maxLines,
                                "\(c.id) \(language)/\(kind) footer")
                    }
                    checked += 1
                }
            }
        }
        #expect(checked > 3000)
    }

    @Test func layoutsUseTheDesignTokens() {
        for language in ContentLanguage.allCases {
            for kind in WidgetKind.allCases where kind != .rectangular {
                let l = WidgetLayout.layout(kind, interface: language)
                for spec in [l.arabic, l.translation, l.footer].compactMap({ $0 }) {
                    let style = HadithWidgetView.style(for: spec)
                    #expect(style.fontName == spec.font && Double(style.size) == spec.size
                            && Double(style.lineHeight) == spec.lineHeight, "\(language)/\(kind) \(spec.font) \(spec.size)")
                }
            }
        }
    }

    @Test func deepLinksRoundTrip() {
        #expect(DeepLink.hadithID(from: DeepLink.url(hadithID: 5346)) == 5346)
        #expect(DeepLink.hadithID(from: URL(string: "https://example.com/hadith/5")!) == nil)
    }

    private func lines(_ text: String, _ spec: WidgetTextSpec, width: Double) -> Int {
        let font = spec.font == "system" ? UIFont.systemFont(ofSize: spec.size) : UIFont(name: spec.font, size: spec.size)!
        let storage = NSTextStorage(string: text, attributes: [.font: font])
        let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        let manager = NSLayoutManager()
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        var count = 0, index = 0
        while index < manager.numberOfGlyphs {
            var range = NSRange()
            manager.lineFragmentRect(forGlyphAt: index, effectiveRange: &range)
            index = NSMaxRange(range)
            count += 1
        }
        return count
    }
}

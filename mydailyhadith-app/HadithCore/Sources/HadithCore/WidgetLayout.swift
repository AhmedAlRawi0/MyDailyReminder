/// Widget layouts (SPEC 5.6, DESIGN.md 7). The single source for both sides of the fit rule:
/// `tools/build-db` measures each title with these fonts, widths and line limits to build the
/// widget pools, and the widget draws with the same values. Widths are the content widths on the
/// smallest iPhone iOS 17 supports (iPhone SE: small 148 pt and medium and large 321 pt wide,
/// less 16 pt margins; Lock Screen rectangular about 157 pt).
public enum WidgetKind: String, CaseIterable, Codable, Sendable {
    case small, medium, large, rectangular
}

public struct WidgetTextSpec: Sendable, Equatable {
    /// PostScript name of a bundled font, or "system" for the system font (Lock Screen).
    public let font: String
    public let size: Double
    public let lineHeight: Double
    public let maxLines: Int
}

public struct WidgetLayout: Sendable, Equatable {
    public let kind: WidgetKind
    public let width: Double
    /// The Arabic title, when this layout shows it.
    public let arabic: WidgetTextSpec?
    /// The translated title, when this layout shows it.
    public let translation: WidgetTextSpec?
    /// The footer: the dara, then the grade, then " · " and the takhrij when the whole line fits.
    /// Nil for the small widget (the dara sits above the title) and the Lock Screen (title only).
    public let footer: WidgetTextSpec?

    /// Measuring subtracts this from the width, so small differences between CoreText on the Mac
    /// and the phone's text layout cannot push a title past its line limit.
    public static let measuringMargin = 6.0
    /// Width the footer's dara and gap take before its text.
    public static let footerInset = 22.0
    public static let footerSeparator = " · "

    static let amiri = "Amiri-Regular", literata = "Literata-12ptMedium", readex = "ReadexPro-Regular"
    static let caption = WidgetTextSpec(font: readex, size: 13, lineHeight: 18, maxLines: 1)

    public static func layout(_ kind: WidgetKind, interface: ContentLanguage) -> WidgetLayout {
        let arabicUI = interface == .ar
        switch kind {
        case .small:
            return WidgetLayout(kind: kind, width: 116,
                                arabic: arabicUI ? .init(font: amiri, size: 17, lineHeight: 28, maxLines: 3) : nil,
                                translation: arabicUI ? nil : .init(font: literata, size: 13, lineHeight: 17, maxLines: 5),
                                footer: nil)  // A glance: the dara and the title. The grade does not fit beside it.
        case .medium:
            return WidgetLayout(kind: kind, width: 289,
                                arabic: arabicUI ? .init(font: amiri, size: 19, lineHeight: 34, maxLines: 2) : nil,
                                translation: arabicUI ? nil : .init(font: literata, size: 15, lineHeight: 21, maxLines: 4),
                                footer: caption)
        case .large:
            return WidgetLayout(kind: kind, width: 289,
                                arabic: .init(font: amiri, size: 19, lineHeight: 34, maxLines: arabicUI ? 6 : 3),
                                translation: arabicUI ? nil : .init(font: literata, size: 16, lineHeight: 24, maxLines: 5),
                                footer: .init(font: readex, size: 13, lineHeight: 18, maxLines: 2))
        case .rectangular:
            let title = WidgetTextSpec(font: "system", size: 13, lineHeight: 16, maxLines: 4)
            return WidgetLayout(kind: kind, width: 150,
                                arabic: arabicUI ? title : nil, translation: arabicUI ? nil : title, footer: nil)
        }
    }
}

extension WidgetLayout {
    /// Conservative content widths and line budgets for Glance. Android also checks the actual
    /// pixel bounds with StaticLayout before rendering a candidate.
    public static func androidLayouts(interface language: ContentLanguage) -> [(String, WidgetLayout)] {
        let arabicUI = language == .ar
        return [
            ("androidSmall", .init(kind: .small, width: 120,
                arabic: arabicUI ? .init(font: amiri, size: 17, lineHeight: 28, maxLines: 2) : nil,
                translation: arabicUI ? nil : .init(font: literata, size: 13, lineHeight: 17, maxLines: 3),
                footer: nil)),
            ("androidMedium", .init(kind: .medium, width: 204,
                arabic: arabicUI ? .init(font: amiri, size: 19, lineHeight: 34, maxLines: 2) : nil,
                translation: arabicUI ? nil : .init(font: literata, size: 15, lineHeight: 21, maxLines: 3),
                footer: caption)),
            ("androidLarge", .init(kind: .large, width: 204,
                arabic: .init(font: amiri, size: 19, lineHeight: 34, maxLines: arabicUI ? 5 : 3),
                translation: arabicUI ? nil : .init(font: literata, size: 16, lineHeight: 24, maxLines: 4),
                footer: .init(font: readex, size: 13, lineHeight: 18, maxLines: 2))),
        ]
    }
}

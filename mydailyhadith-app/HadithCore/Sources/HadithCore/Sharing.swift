/// Copy with reference (SPEC 5.5): the hadith text and its source, exactly as given, in plain text.
public enum ReferenceText {
    /// Arabic text, then the translation, then "grade — takhrij", then the HadeethEnc link. Pass no
    /// translation in the Arabic interface; `source` is the language whose grade and takhrij to use.
    public static func copy(arabic: String?, translation: String?, grade: String, takhrij: String, link: String?) -> String {
        var blocks = [arabic, translation].compactMap { $0 }.filter(DisplayText.hasContent)
        let source = [grade, takhrij].map(DisplayText.unwrapped).filter(DisplayText.hasContent).joined(separator: " — ")
        var tail: [String] = []
        if !source.isEmpty { tail.append(source) }
        if let link, DisplayText.hasContent(link) { tail.append("HadeethEnc.com: " + link) }
        if !tail.isEmpty { blocks.append(tail.joined(separator: "\n")) }
        return blocks.joined(separator: "\n\n")
    }
}

/// When a hadith may be shared as an image (SPEC 5.5): only when its whole text fits the image at
/// a readable size. The image is `width` points wide (rendered at 3x) and between `minHeight` and
/// `maxHeight` tall (4:5 to 9:16); text may shrink to `scales.last` and no further.
public enum ShareImageRule {
    public static let width = 360.0
    public static let minHeight = 450.0
    public static let maxHeight = 640.0
    public static let scales: [Double] = [1.0, 0.9, 0.8]

    /// The largest text scale at which the measured card height fits, or nil when none does.
    public static func scale(measuringHeight: (Double) -> Double) -> Double? {
        scales.first { measuringHeight($0) <= maxHeight }
    }
}

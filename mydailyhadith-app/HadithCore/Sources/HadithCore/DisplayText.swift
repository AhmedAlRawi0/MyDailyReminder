/// The only presentational changes allowed to source text (SPEC 3.1). Each returns the
/// source's own characters; nothing is reworded. Lengths count Unicode scalars and "blank"
/// means only the characters in `blank`, so Swift and Kotlin agree exactly.
public enum DisplayText {
    static let blank: Set<Unicode.Scalar> = [" ", "\t", "\n", "\r", "\u{00A0}"]

    /// Drops square brackets that wrap the whole grade or takhrij field: "[Authentic hadith]" -> "Authentic hadith".
    /// Brackets inside the text, or an outer pair that does not belong together, stay as they are.
    public static func unwrapped(_ field: String) -> String {
        let scalars = Array(field.unicodeScalars)
        guard scalars.count >= 2, scalars.first == "[", scalars.last == "]" else { return field }
        var depth = 0
        for s in scalars.dropFirst().dropLast() {
            if s == "[" { depth += 1 }
            if s == "]" { depth -= 1; if depth < 0 { return field } }
        }
        guard depth == 0 else { return field }
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars.dropFirst().dropLast())
        return String(view)
    }

    /// A grade too long or multi-line for the badge is set as a note block instead (DESIGN.md, SourceLine).
    public static func isLongGrade(_ grade: String) -> Bool {
        let shown = unwrapped(grade)
        return shown.unicodeScalars.contains("\n") || shown.unicodeScalars.count > 40
    }

    /// Benefits become a list, one source line per item; blank lines are skipped. Each item is the line as written.
    public static func benefitLines(_ benefits: String) -> [String] {
        // Split on the scalar, not the Character: Swift treats "\r\n" as one Character.
        benefits.unicodeScalars.split(separator: "\n", omittingEmptySubsequences: true)
            .map { String(String.UnicodeScalarView($0)) }
            .filter(hasContent)
    }

    /// Whether a source field has anything to show; empty fields are left out (SPEC 3.1).
    public static func hasContent(_ field: String) -> Bool {
        !field.unicodeScalars.allSatisfy { blank.contains($0) }
    }
}

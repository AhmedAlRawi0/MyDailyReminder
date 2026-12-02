import Foundation

/// Folds text for search matching (SPEC 5.3). Used for index columns and queries only;
/// never for anything displayed.
///
/// Steps, mirrored exactly in `android/core` and the reference in `scripts/vectors/generate_core.py`:
/// NFKC, lowercase, NFD; drop every combining mark (tashkeel, Latin accents, hamza above
/// and below), tatweel and the small waw and ya; fold ٱ to ا, ة to ه and ى to ي; map
/// Arabic-Indic and Persian digits to ASCII; every run of characters that are not letters
/// or digits becomes one space; trim.
public enum TextNormalizer {
    public static func normalize(_ text: String) -> String {
        let prepared = text.precomposedStringWithCompatibilityMapping
            .lowercased()
            .decomposedStringWithCanonicalMapping
        var out = String.UnicodeScalarView()
        var pendingSpace = false
        for scalar in prepared.unicodeScalars {
            guard let mapped = fold(scalar) else { continue }
            if isWordScalar(mapped) {
                if pendingSpace && !out.isEmpty { out.append(" ") }
                pendingSpace = false
                out.append(mapped)
            } else {
                pendingSpace = true
            }
        }
        return String(out)
    }

    private static func fold(_ s: Unicode.Scalar) -> Unicode.Scalar? {
        switch s.properties.generalCategory {
        case .nonspacingMark, .spacingMark, .enclosingMark: return nil
        default: break
        }
        switch s.value {
        case 0x0640, 0x06E5, 0x06E6: return nil                  // tatweel, small waw, small ya
        case 0x0671: return "\u{0627}"                           // ٱ -> ا
        case 0x0629: return "\u{0647}"                           // ة -> ه
        case 0x0649: return "\u{064A}"                           // ى -> ي
        case 0x0660...0x0669: return Unicode.Scalar(0x30 + s.value - 0x0660)
        case 0x06F0...0x06F9: return Unicode.Scalar(0x30 + s.value - 0x06F0)
        default: return s
        }
    }

    private static func isWordScalar(_ s: Unicode.Scalar) -> Bool {
        switch s.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
             .decimalNumber, .letterNumber, .otherNumber:
            return true
        default:
            return false
        }
    }
}

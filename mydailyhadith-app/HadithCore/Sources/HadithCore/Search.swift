/// A parsed search (SPEC 5.3): words that must all match, quoted phrases, and a prefix on the
/// last word. Everything is normalised with `TextNormalizer`, so the query meets the index on
/// the same terms. Mirrored by the reference in scripts/vectors/generate_core.py.
public struct SearchQuery: Equatable, Sendable {
    public enum Term: Equatable, Sendable {
        case word(String)
        case phrase([String])
    }

    public let terms: [Term]
    /// The last term is a word of two or more characters, matched as a prefix ("chari" finds "charity").
    public let prefixLast: Bool
    /// The query is a HadeethEnc number (ASCII or Arabic-Indic digits).
    public let hadithNumber: Int?

    public var isEmpty: Bool { terms.isEmpty }

    static let quotes: Set<Character> = ["\"", "\u{201C}", "\u{201D}", "\u{00AB}", "\u{00BB}"]

    public static func parse(_ raw: String) -> SearchQuery {
        var segments: [(phrase: Bool, text: String)] = []
        var inside = false, current = ""
        for ch in raw {
            if quotes.contains(ch) {
                segments.append((inside, current))
                current = ""
                inside.toggle()
            } else {
                current.append(ch)
            }
        }
        segments.append((false, current))  // an unclosed quote counts as plain words

        var terms: [Term] = []
        for segment in segments {
            let words = words(of: segment.text)
            if !segment.phrase || words.count == 1 {
                terms += words.map(Term.word)
            } else if !words.isEmpty {
                terms.append(.phrase(words))
            }
        }
        let flat = words(of: raw)
        var number: Int?
        if flat.count == 1, let only = flat.first, only.count <= 9,
           only.unicodeScalars.allSatisfy({ ("0"..."9").contains($0) }) {
            number = Int(only)
        }
        var prefix = false
        if case .word(let last)? = terms.last { prefix = last.unicodeScalars.count >= 2 }
        return SearchQuery(terms: terms, prefixLast: prefix, hadithNumber: number)
    }

    /// The FTS4 MATCH expression (standard query syntax), for the whole record or one column.
    /// Phrases cannot be limited to a column in that syntax, so a column expression keeps the
    /// phrase for the record and requires each of its words in the column.
    public func matchExpression(column: String? = nil) -> String? {
        var parts: [String] = []
        let col = column.map { "\($0):" } ?? ""
        for (i, term) in terms.enumerated() {
            let star = i == terms.count - 1 && prefixLast ? "*" : ""
            switch term {
            case .word(let w):
                parts.append(col + w + star)
            case .phrase(let ws):
                parts.append("\"" + ws.joined(separator: " ") + "\"")
                if column != nil { parts += ws.map { col + $0 } }
            }
        }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    static func words(of text: String) -> [String] {
        TextNormalizer.normalize(text).split(separator: " ").map(String.init)
    }
}

/// Where the query's words occur in displayed text, as Unicode scalar offsets, so the reader
/// can tint them. The text itself is untouched.
public enum Highlighter {
    public static func ranges(in text: String, query: SearchQuery) -> [Range<Int>] {
        var exact = Set<String>()
        var prefix: String?
        for (i, term) in query.terms.enumerated() {
            switch term {
            case .phrase(let ws): exact.formUnion(ws)
            case .word(let w):
                if i == query.terms.count - 1 && query.prefixLast { prefix = w } else { exact.insert(w) }
            }
        }
        guard !exact.isEmpty || prefix != nil else { return [] }
        let scalars = Array(text.unicodeScalars)
        var ranges: [Range<Int>] = []
        var start: Int?
        for i in 0...scalars.count {
            if i < scalars.count, isWordScalar(scalars[i]) {
                if start == nil { start = i }
            } else if let s = start {
                var view = String.UnicodeScalarView()
                view.append(contentsOf: scalars[s..<i])
                let tokens = SearchQuery.words(of: String(view))
                if tokens.contains(where: { exact.contains($0) || (prefix.map($0.hasPrefix) ?? false) }) {
                    ranges.append(s..<i)
                }
                start = nil
            }
        }
        return ranges
    }

    static func isWordScalar(_ s: Unicode.Scalar) -> Bool {
        if s.value == 0x0640 { return true }
        switch s.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
             .decimalNumber, .letterNumber, .otherNumber, .nonspacingMark, .spacingMark, .enclosingMark:
            return true
        default:
            return false
        }
    }
}

/// Result order (SPEC 5.3): best column first (0 title, 1 hadith text, 2 explanation and benefits,
/// 3 takhrij, 4 words spread across columns), then the daily order, then the HadeethEnc number.
public enum SearchRanking {
    public static func ordered(_ ranks: [Int: Int], dailyPosition: [Int: Int]) -> [Int] {
        ranks.keys.sorted { a, b in
            let ka = (ranks[a]!, dailyPosition[a] ?? Int.max, a)
            let kb = (ranks[b]!, dailyPosition[b] ?? Int.max, b)
            return ka < kb
        }
    }
}

extension HadithCollection {
    /// The filter label: the collection's most common spelling in that language's takhrij.
    public func label(_ language: ContentLanguage) -> String {
        switch language {
        case .ar:
            switch self {
            case .bukhari: "البخاري"; case .muslim: "مسلم"; case .abuDawud: "أبو داود"; case .tirmidhi: "الترمذي"
            case .nasai: "النسائي"; case .ibnMajah: "ابن ماجه"; case .ahmad: "أحمد"; case .malik: "مالك"; case .darimi: "الدارمي"
            }
        case .en:
            switch self {
            case .bukhari: "Bukhari"; case .muslim: "Muslim"; case .abuDawud: "Abu Daoud"; case .tirmidhi: "At-Termedhy"
            case .nasai: "An-Nasaa’i"; case .ibnMajah: "Ibn Majah"; case .ahmad: "Ahmad"; case .malik: "Maalik"; case .darimi: "Ad-Daarimi"
            }
        case .fr:
            switch self {
            case .bukhari: "Al-Bukhârî"; case .muslim: "Muslim"; case .abuDawud: "Abû Dâwud"; case .tirmidhi: "At-Tirmidhî"
            case .nasai: "An-Nassâ'î"; case .ibnMajah: "Ibn Mâjah"; case .ahmad: "Aḥmad"; case .malik: "Mâlik"; case .darimi: "Ad-Dârimî"
            }
        }
    }
}

/// Filters ranked matches by the exact translation, leaving their order intact.
public struct TranslationMatches: Sendable {
    public let ids: [Int]
    public let hiddenCount: Int

    public init(_ ordered: [Int], available: Set<Int>?) {
        ids = available.map { have in ordered.filter(have.contains) } ?? ordered
        hiddenCount = ordered.count - ids.count
    }
}

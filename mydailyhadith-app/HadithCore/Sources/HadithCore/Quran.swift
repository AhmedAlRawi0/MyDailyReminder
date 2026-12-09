import Foundation

/// Reading coordinates in the bundled Hafs edition. Positions are zero-based ayah offsets.
public struct QuranEdition: Decodable, Sendable {
    public struct Ayah: Decodable, Sendable {
        public let chapter: Int
        public let number: Int
        public let text: String
        public let bismillah: String?
    }

    public struct Chapter: Decodable, Sendable {
        public let number: Int
        public let arabic: String
        public let transliteration: String
        public let start: Int
    }

    public struct Run: Decodable, Sendable {
        public let ayah: Int
        public let start: Int
        public let end: Int
        public let endsAyah: Bool
    }

    public struct Line: Decodable, Sendable {
        public enum Kind: String, Decodable, Sendable { case text, surah, bismillah }

        public let kind: Kind
        public let value: Int?
        public let runs: [Run]?
        public let centered: Bool?
    }

    public struct Piece: Sendable {
        public let text: String
        public let marker: Bool
        public var isPause: Bool {
            text.unicodeScalars.count == 1 && text.unicodeScalars.contains { (0x06D6...0x06DC).contains($0.value) }
        }
        public var needsFallback: Bool { text.unicodeScalars.contains { $0.value == 0x06EA || $0.value == 0x06EB } }
    }

    public let ayahs: [Ayah]
    public let chapters: [Chapter]
    public let pages: [Int]
    public let juzs: [Int]
    public let hizbs: [Int]
    public let layout: [[Line]]

    public func text(for run: Run) -> String {
        let source = ayahs[run.ayah].text as NSString
        return source.substring(with: NSRange(location: run.start, length: run.end - run.start))
    }

    /// The text pieces are verbatim slices. Verse numbers are separate display pieces.
    public func pieces(on line: Line) -> [Piece] {
        switch line.kind {
        case .surah:
            return line.value.map { [Piece(text: chapters[$0 - 1].arabic, marker: false)] } ?? []
        case .bismillah:
            return line.value.flatMap { ayahs[$0].bismillah }.map { [Piece(text: $0, marker: false)] } ?? []
        case .text:
            let runs = line.runs ?? []
            return runs.enumerated().flatMap { index, run in
                var parts = text(for: run).components(separatedBy: " ").enumerated().flatMap { n, word in
                    n == 0 ? [Piece(text: word, marker: false)] : [Piece(text: " ", marker: false), Piece(text: word, marker: false)]
                }
                if run.endsAyah {
                    let space = index + 1 == runs.count ? [] : [Piece(text: " ", marker: false)]
                    parts += [Piece(text: " ", marker: false),
                              Piece(text: "۝" + Self.arabicNumber(ayahs[run.ayah].number), marker: true)] + space
                }
                return parts
            }
        }
    }

    public static func arabicNumber(_ number: Int) -> String {
        String(number).map { Character(UnicodeScalar(0x0660 + ($0.wholeNumberValue ?? 0))!) }
            .reduce(into: "") { $0.append($1) }
    }

    public func page(at position: Int) -> Int {
        pages.lastIndex(where: { $0 <= position }) ?? 0
    }

    public func ayahs(on page: Int) -> Range<Int> {
        pages[page]..<(pages.indices.contains(page + 1) ? pages[page + 1] : ayahs.count)
    }
}

/// The search index stores folded text separately from the edition's verbatim display text.
public struct QuranAyahSearch: Sendable {
    private let text: [String]
    private let references: [String: Int]

    public init(edition: QuranEdition) {
        text = edition.ayahs.map { TextNormalizer.normalize($0.text) }
        references = Dictionary(uniqueKeysWithValues: edition.ayahs.enumerated().map {
            ("\($0.element.chapter) \($0.element.number)", $0.offset)
        })
    }

    public func matches(_ query: String) -> [Int] {
        let term = TextNormalizer.normalize(query)
        guard !term.isEmpty else { return [] }
        if query.contains(":") { return references[term].map { [$0] } ?? [] }
        return text.indices.filter { text[$0].contains(term) }
    }
}

public struct QuranPaging: Sendable {
    public let pageCount: Int
    public let spreads: Bool

    public init(pageCount: Int, spreads: Bool) {
        self.pageCount = pageCount
        self.spreads = spreads
    }

    public var count: Int { spreads ? (pageCount + 1) / 2 : pageCount }

    public func group(for page: Int) -> Int {
        spreads ? page / 2 : page
    }

    /// Al-Fatihah and the opening of Al-Baqarah face each other in the Madani edition.
    public func pages(in group: Int) -> Range<Int> {
        let size = spreads ? 2 : 1
        let first = group * size
        return first..<min(pageCount, first + size)
    }
}

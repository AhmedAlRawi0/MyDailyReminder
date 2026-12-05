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

    public let ayahs: [Ayah]
    public let chapters: [Chapter]
    public let pages: [Int]
    public let juzs: [Int]

    public func page(at position: Int) -> Int {
        pages.lastIndex(where: { $0 <= position }) ?? 0
    }

    public func ayahs(on page: Int) -> Range<Int> {
        pages[page]..<(pages.indices.contains(page + 1) ? pages[page + 1] : ayahs.count)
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

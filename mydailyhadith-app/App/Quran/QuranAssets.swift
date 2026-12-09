import Foundation
import HadithCore

@MainActor
enum QuranAssets {
    static let vectors: QuranVectorStore? = Bundle.main.url(forResource: "madani", withExtension: "vector")
        .flatMap { try? QuranVectorStore(url: $0) }

    static let edition: QuranEdition? = {
        guard let url = Bundle.main.url(forResource: "quran", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let edition = try? JSONDecoder().decode(QuranEdition.self, from: data),
              edition.pages.count == 604, edition.layout.count == edition.pages.count else { return nil }
        return edition
    }()
}

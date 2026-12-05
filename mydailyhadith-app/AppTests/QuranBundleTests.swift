import Testing
import UIKit
@testable import MyDailyHadith

@MainActor
struct QuranBundleTests {
    @Test func theFullEditionAndPrintedPagesAreBundled() throws {
        let edition = try #require(QuranAssets.edition)
        #expect(edition.chapters.count == 114)
        #expect(edition.ayahs.count == 6236)
        #expect(edition.juzs.count == 30)
        #expect(edition.pages.count == 604)
        #expect(edition.pages[1] == 7)
        #expect(edition.ayahs[edition.chapters[8].start].bismillah == nil)
        #expect(edition.ayahs[edition.chapters[1].start].bismillah != nil)
        #expect(edition.pages.indices.flatMap(edition.ayahs(on:)) == Array(edition.ayahs.indices))
        #expect(QuranAssets.pageImage(-1) == nil)
        #expect(QuranAssets.pageImage(edition.pages.count) == nil)
        for page in [0, 2, 249, 603] {
            let image = try #require(QuranAssets.pageImage(page).flatMap { UIImage(data: $0) })
            #expect(image.size.width == 1000)
            #expect(image.size.height > image.size.width)
        }
    }
}

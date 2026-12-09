import Testing
import HadithCore
import SwiftUI
@testable import MyDailyHadith

@MainActor
struct QuranBundleTests {
    @Test func theFullEditionAndLayoutAreBundled() throws {
        let edition = try #require(QuranAssets.edition)
        #expect(edition.chapters.count == 114)
        #expect(edition.ayahs.count == 6236)
        #expect(edition.juzs.count == 30)
        #expect(edition.hizbs.count == 60)
        #expect(stride(from: 0, to: 60, by: 2).map { edition.hizbs[$0] } == edition.juzs)
        #expect(edition.hizbs[11] == 695)
        #expect(edition.page(at: edition.hizbs[11]) == 111)
        #expect(edition.pages.count == 604)
        #expect(edition.pages[1] == 7)
        #expect(edition.ayahs[edition.chapters[8].start].bismillah == nil)
        #expect(edition.ayahs[edition.chapters[1].start].bismillah != nil)
        #expect(edition.pages.indices.flatMap(edition.ayahs(on:)) == Array(edition.ayahs.indices))
        #expect(edition.layout.map(\.count) == [8, 8] + Array(repeating: 15, count: 602))
        #expect(edition.layout[603].count(where: { $0.kind == .surah }) == 3)
        #expect(edition.layout[186].allSatisfy { $0.kind != .bismillah })
        #expect(Bundle.main.url(forResource: "MadaniLayout-NOTICE", withExtension: "txt") != nil)
    }

    @Test func everyPrintedPageHasItsOwnVerifiedAyahRegions() throws {
        let edition = try #require(QuranAssets.edition)
        let vectors = try #require(QuranAssets.vectors)
        let frame = CGRect(x: 0, y: 0, width: QuranVectorPage.width, height: QuranVectorPage.height)
        for page in edition.pages.indices {
            let leaf = try vectors.page(page)
            #expect(leaf.paths.allSatisfy { !$0.isEmpty })
            #expect(Set(leaf.regions.map(\.ayah)) == Set(edition.ayahs(on: page)))
            #expect(leaf.regions.allSatisfy { frame.contains($0.bounds) })
            #expect(leaf.ayah(at: CGPoint(x: -100, y: -100)) == nil)
        }
        let pageThree = try vectors.page(2)
        let region = try #require(pageThree.regions.first { edition.ayahs[$0.ayah].number == 7 })
        #expect(pageThree.ayah(at: CGPoint(x: region.bounds.midX, y: region.bounds.midY)) == region.ayah)
    }

    @Test func ayahSearchFindsTheSameSourceFromTextOrReference() throws {
        let edition = try #require(QuranAssets.edition)
        let index = QuranAyahSearch(edition: edition)
        for query in ["2:7", "٢:٧", "۲:۷"] {
            #expect(index.matches(query) == [13])
        }
        #expect(index.matches("ختم الله على قلوبهم").contains(13))
        #expect(index.matches("2:999").isEmpty)
        #expect(index.matches(" ").isEmpty)
    }

    @Test func liveLinesReconstructEveryTanzilAyah() throws {
        let edition = try #require(QuranAssets.edition)
        var reconstructed = Array(repeating: "", count: edition.ayahs.count)
        var fallbackCount = 0
        for (page, lines) in edition.layout.enumerated() {
            let runs = lines.flatMap { $0.runs ?? [] }
            #expect(runs.filter(\.endsAyah).map(\.ayah) == Array(edition.ayahs(on: page)))
            for run in runs {
                #expect(reconstructed[run.ayah].utf16.count == run.start)
                reconstructed[run.ayah] += edition.text(for: run)
            }
            for line in lines {
                fallbackCount += edition.pieces(on: line).count(where: \.needsFallback)
            }
        }
        for (index, source) in edition.ayahs.enumerated() {
            #expect(reconstructed[index].utf8.elementsEqual(source.text.utf8))
        }
        #expect(fallbackCount == 2)
    }
}

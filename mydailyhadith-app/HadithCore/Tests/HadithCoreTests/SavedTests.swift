import Foundation
import Testing
@testable import HadithCore

@Test func savingTogglesAndKeepsNewestFirst() {
    var lib = SavedLibrary()
    lib.save(1, at: Date(timeIntervalSince1970: 1))
    lib.save(2, at: Date(timeIntervalSince1970: 2))
    lib.save(1)  // already saved: no change
    #expect(lib.items.map(\.hadithID) == [2, 1])
    lib.toggle(2)
    #expect(!lib.isSaved(2) && lib.isSaved(1))
}

@Test func foldersFileSavedHadiths() throws {
    var lib = SavedLibrary()
    let fMade = lib.createFolder(named: "  Evidence on parents  ")
    let f = try #require(fMade)
    #expect(lib.folders.first?.name == "Evidence on parents")
    #expect(lib.createFolder(named: "   ") == nil)
    lib.setHadith(7, inFolder: f, true)
    #expect(lib.isSaved(7))  // filing saves it
    #expect(lib.folders(containing: 7).map(\.id) == [f])
    lib.setHadith(7, inFolder: f, false)
    #expect(lib.isSaved(7))  // taking it out keeps it saved
    lib.setHadith(7, inFolder: f, true)
    lib.unsave(7)
    #expect(lib.folders.first?.hadithIDs == [])  // unsaving removes it from folders
}

@Test func deletingAFolderKeepsItsHadiths() throws {
    var lib = SavedLibrary()
    let fMade = lib.createFolder(named: "A")
    let f = try #require(fMade)
    lib.setHadith(3, inFolder: f, true)
    lib.deleteFolder(f)
    #expect(lib.folders.isEmpty && lib.isSaved(3))
}

@Test func foldersReorderAndRename() throws {
    var lib = SavedLibrary()
    let aMade = lib.createFolder(named: "A")
    let a = try #require(aMade)
    let bMade = lib.createFolder(named: "B")
    let b = try #require(bMade)
    let cMade = lib.createFolder(named: "C")
    let c = try #require(cMade)
    lib.moveFolders(fromOffsets: [2], toOffset: 0)
    #expect(lib.folders.map(\.id) == [c, a, b])
    lib.moveFolders(fromOffsets: [0], toOffset: 3)
    #expect(lib.folders.map(\.id) == [a, b, c])
    lib.renameFolder(b, to: "Bee")
    lib.renameFolder(b, to: "")
    #expect(lib.folders[1].name == "Bee")
}

@Test func notesSaveAndAreTrimmed() {
    var lib = SavedLibrary()
    lib.setNote("   ", for: 9)
    #expect(!lib.isSaved(9))  // an empty note does not save
    lib.setNote("  my note \n", for: 9)
    #expect(lib.isSaved(9) && lib.note(for: 9) == "my note")
    lib.setNote(String(repeating: "x", count: 5000), for: 9)
    #expect(lib.note(for: 9).count == SavedLibrary.maxNoteLength)
}

@Test func savedStoreRoundTrips() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let store = SavedStore(directory: dir)
    #expect(store.load() == SavedLibrary())
    var lib = SavedLibrary()
    lib.save(5346, at: Date(timeIntervalSince1970: 1_800_000_000))
    lib.setNote("note", for: 5346)
    _ = lib.createFolder(named: "F", id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!)
    try store.save(lib)
    #expect(store.load() == lib)
    try FileManager.default.removeItem(at: dir)
}

@Test func shareImageRuleChoosesTheLargestFittingScale() {
    #expect(ShareImageRule.scale { _ in 500 } == 1.0)
    #expect(ShareImageRule.scale { 700 * $0 } == 0.9)  // 630 at 0.9
    #expect(ShareImageRule.scale { _ in 900 } == nil)
}

struct CopyVectors: Decodable {
    struct Case: Decodable { let arabic: String?; let translation: String?; let grade: String; let takhrij: String; let link: String?; let out: String }
    struct ArabicOnly: Decodable { let record: SourceHadith; let copy: String }
    let arabicOnly: ArabicOnly
    let referenceCopy: [Case]
    static let shared: CopyVectors = {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("tests/vectors/core.json")
        return try! JSONDecoder().decode(CopyVectors.self, from: Data(contentsOf: url))
    }()
}

@Test func referenceCopyMatchesVectors() {
    for v in CopyVectors.shared.referenceCopy {
        #expect(ReferenceText.copy(arabic: v.arabic, translation: v.translation, grade: v.grade, takhrij: v.takhrij, link: v.link) == v.out)
    }
}

@Test func arabicOnlyDisplayMatchesVectors() {
    let v = CopyVectors.shared.arabicOnly
    let r = HadithRecord(id: v.record.id, gradeClass: .detailed, hasFrench: false, fields: [.ar: v.record.ar])
    for language in ContentLanguage.allCases {
        #expect(r.translation(for: language) == nil)
        #expect(r.showsArabic(for: language, preference: false))
        #expect(r.sourceLink(for: language) == v.record.ar.link)
    }
}

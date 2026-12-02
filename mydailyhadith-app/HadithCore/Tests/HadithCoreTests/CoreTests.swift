import Foundation
import Testing
@testable import HadithCore

@Test func normaliserIsIdempotent() {
    for v in Vectors.shared.normalize {
        #expect(TextNormalizer.normalize(v.out) == v.out)
    }
}

@Test func shuffleIsAPermutation() {
    let ids = Array(1...751)
    #expect(DailyOrder.shuffled(ids, seed: DailyOrder.baseSeed).sorted() == ids)
    #expect(DailyOrder.shuffled(ids, seed: DailyOrder.baseSeed) != ids)
}

@Test func updatingKeepsDaysAlreadyShown() {
    let first = DailyOrder.updated(existing: [], pool: Set(1...100))
    let second = DailyOrder.updated(existing: first, pool: Set(1...120))
    #expect(Array(second.prefix(100)) == first)
    #expect(Set(second) == Set(1...120))
}

@Test func gradeTableRejectsUnknownGrades() throws {
    let json = Data(#"{"classes":[{"grade_ar":"صحيح","class":"authentic"}]}"#.utf8)
    let table = try GradeClassTable(json: json)
    #expect(try table.gradeClass(of: "صحيح") == .authentic)
    #expect(throws: GradeClassTable.UnmappedGrade.self) { try table.gradeClass(of: "حسن") }
}

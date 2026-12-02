import Foundation
import Testing
@testable import HadithCore

/// The shared vectors in tests/vectors/core.json; android/core passes the same file.
struct Vectors: Decodable {
    struct Normalize: Decodable { let `in`: String; let out: String }
    struct DayNumber: Decodable { let date: String; let day: Int }
    struct DailyIndex: Decodable { let day: Int; let count: Int; let index: Int }
    struct SplitMix: Decodable { let seed: UInt64; let first: [String] }
    struct Shuffle: Decodable { let seed: UInt64; let `in`: [Int]; let out: [Int] }
    struct Updated: Decodable { let existing: [Int]; let pool: [Int]; let out: [Int] }
    struct Collections: Decodable { let takhrij_ar: String; let out: [String] }
    let normalize: [Normalize]
    let dayNumber: [DayNumber]
    let dailyIndex: [DailyIndex]
    let splitmix64: [SplitMix]
    let shuffle: [Shuffle]
    let updatedOrder: [Updated]
    let collections: [Collections]

    static let shared: Vectors = {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("tests/vectors/core.json")
        return try! JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
    }()
}

@Test func normaliseMatchesVectors() {
    for v in Vectors.shared.normalize {
        #expect(TextNormalizer.normalize(v.in) == v.out, "normalize(\(v.in))")
    }
}

@Test func dayNumberMatchesVectors() {
    for v in Vectors.shared.dayNumber {
        let p = v.date.split(separator: "-").map { Int($0)! }
        #expect(DailyOrder.dayNumber(year: p[0], month: p[1], day: p[2]) == v.day, "\(v.date)")
    }
}

@Test func dailyIndexMatchesVectors() {
    for v in Vectors.shared.dailyIndex {
        #expect(DailyOrder.index(dayNumber: v.day, count: v.count) == v.index)
    }
    #expect(DailyOrder.index(dayNumber: 5, count: 0) == nil)
}

@Test func splitMixMatchesVectors() {
    for v in Vectors.shared.splitmix64 {
        var rng = SplitMix64(seed: v.seed)
        #expect(v.first.map { UInt64($0)! } == v.first.map { _ in rng.next() })
    }
}

@Test func shuffleMatchesVectors() {
    for v in Vectors.shared.shuffle {
        #expect(DailyOrder.shuffled(v.in, seed: v.seed) == v.out)
    }
}

@Test func updatedOrderMatchesVectors() {
    for v in Vectors.shared.updatedOrder {
        #expect(DailyOrder.updated(existing: v.existing, pool: Set(v.pool)) == v.out)
    }
}

@Test func collectionsMatchVectors() {
    for v in Vectors.shared.collections {
        #expect(HadithCollection.detect(takhrijAr: v.takhrij_ar).map(\.rawValue) == v.out, "\(v.takhrij_ar)")
    }
}

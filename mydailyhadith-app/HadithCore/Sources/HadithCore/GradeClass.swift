import Foundation

/// Filter class of a grade (SPEC 3.2). The grade text is always displayed as given;
/// the class only decides which grade filter a hadith answers to.
public enum GradeClass: String, Codable, Sendable, CaseIterable {
    case authentic, good, detailed
}

/// `data/grade-classes.json`: every distinct `grade_ar` value mapped to a class.
public struct GradeClassTable: Sendable {
    public struct UnmappedGrade: Error, CustomStringConvertible {
        public let gradeAr: String
        public var description: String { "grade_ar not in data/grade-classes.json: \(gradeAr)" }
    }

    private let classes: [String: GradeClass]

    public init(json: Data) throws {
        struct File: Decodable {
            struct Entry: Decodable { let grade_ar: String; let `class`: GradeClass }
            let classes: [Entry]
        }
        let file = try JSONDecoder().decode(File.self, from: json)
        classes = Dictionary(file.classes.map { ($0.grade_ar, $0.class) }, uniquingKeysWith: { a, _ in a })
    }

    public func gradeClass(of gradeAr: String) throws -> GradeClass {
        guard let c = classes[gradeAr] else { throw UnmappedGrade(gradeAr: gradeAr) }
        return c
    }
}

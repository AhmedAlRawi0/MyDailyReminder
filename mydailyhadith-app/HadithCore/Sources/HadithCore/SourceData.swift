/// `data/build/hadiths.json` as written by `scripts/data/convert.py`: HadeethEnc's
/// cells, verbatim. Read by `tools/build-db`.
public struct SourceFile: Codable, Sendable {
    public let sources: [String: SourceMeta]
    public let hadiths: [SourceHadith]
}

public struct SourceMeta: Codable, Sendable {
    public let file: String
    public let version: String
    public let updated: String
    public let header: String
}

public struct SourceHadith: Codable, Sendable {
    public let id: Int
    public let ar: HadithFields
    public let en: HadithFields?
    public let fr: HadithFields?
}

/// One language's fields. `link` is absent for Arabic, when sourced from the translated exports.
public struct HadithFields: Codable, Sendable, Equatable {
    public let title: String
    public let hadithText: String
    public let explanation: String
    public let benefits: String
    public let grade: String
    public let takhrij: String
    public let link: String?

    public init(title: String, hadithText: String, explanation: String, benefits: String,
                grade: String, takhrij: String, link: String?) {
        self.title = title
        self.hadithText = hadithText
        self.explanation = explanation
        self.benefits = benefits
        self.grade = grade
        self.takhrij = takhrij
        self.link = link
    }

    enum CodingKeys: String, CodingKey {
        case title, explanation, benefits, grade, takhrij, link
        case hadithText = "hadith_text"
    }
}

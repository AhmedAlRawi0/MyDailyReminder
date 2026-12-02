/// A language the content comes in. Arabic is the original; English and French are HadeethEnc's translations.
public enum ContentLanguage: String, Codable, Sendable, CaseIterable {
    case ar, en, fr
}

/// One hadith as the app shows it: the source fields for each language it has, unchanged.
public struct HadithRecord: Sendable, Identifiable, Equatable {
    public let id: Int
    public let gradeClass: GradeClass
    public let hasFrench: Bool
    public let fields: [ContentLanguage: HadithFields]

    public init(id: Int, gradeClass: GradeClass, hasFrench: Bool, fields: [ContentLanguage: HadithFields]) {
        self.id = id
        self.gradeClass = gradeClass
        self.hasFrench = hasFrench
        self.fields = fields
    }

    public var arabic: HadithFields? { fields[.ar] }

    public func showsArabic(for interface: ContentLanguage, preference: Bool) -> Bool {
        interface == .ar || preference || translation(for: interface) == nil
    }

    public func sourceLink(for interface: ContentLanguage) -> String? {
        translation(for: interface)?.fields.link ?? arabic?.link ?? fields[.en]?.link
    }

    /// The translation to show for an interface language (SPEC 5.9): none in Arabic; French when
    /// the source has it; otherwise English, which `isFallback` marks so the UI can say so.
    public func translation(for interface: ContentLanguage) -> (fields: HadithFields, language: ContentLanguage, isFallback: Bool)? {
        switch interface {
        case .ar: return nil
        case .en: return fields[.en].map { ($0, .en, false) }
        case .fr:
            if let fr = fields[.fr] { return (fr, .fr, false) }
            return fields[.en].map { ($0, .en, true) }
        }
    }
}

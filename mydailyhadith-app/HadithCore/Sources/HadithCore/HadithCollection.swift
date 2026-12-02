/// The collections a takhrij cites, for the collection filter (SPEC 3.2). Detected from
/// `takhrij_ar` after normalisation; the takhrij itself is always displayed as given.
public enum HadithCollection: String, CaseIterable, Codable, Sendable {
    case bukhari, muslim, abuDawud, tirmidhi, nasai, ibnMajah, ahmad, malik, darimi

    private static let single: [String: [HadithCollection]] = table([
        ("البخاري", [.bukhari]), ("مسلم", [.muslim]), ("الترمذي", [.tirmidhi]), ("النسائي", [.nasai]),
        ("أحمد", [.ahmad]), ("مالك", [.malik]), ("الدارمي", [.darimi]),
    ])
    private static let double: [String: [HadithCollection]] = table([
        ("متفق عليه", [.bukhari, .muslim]), ("متفق عليها", [.bukhari, .muslim]),
        ("أبو داود", [.abuDawud]), ("أبي داود", [.abuDawud]), ("ابن ماجه", [.ibnMajah]),
    ])
    private static let firstWords: Set<String> = Set(double.keys.map { String($0.split(separator: " ")[0]) })
    private static let prefixes = ["و", "ل", "ول"]  // "and", "for": وأحمد، لمسلم، ولمسلم
    private static let malikWord = TextNormalizer.normalize("مالك")
    private static let ibnWord = TextNormalizer.normalize("بن")

    /// Collections cited, in `allCases` order.
    public static func detect(takhrijAr: String) -> [HadithCollection] {
        let tokens = TextNormalizer.normalize(takhrijAr).split(separator: " ").map(String.init)
        var found = Set<HadithCollection>()
        for (i, token) in tokens.enumerated() {
            if let name = bare(token, in: Set(single.keys)),
               !(name == malikWord && i > 0 && tokens[i - 1] == ibnWord) {
                found.formUnion(single[name]!)
            }
            if i + 1 < tokens.count, let first = bare(token, in: firstWords),
               let hit = double[first + " " + tokens[i + 1]] {
                found.formUnion(hit)
            }
        }
        return allCases.filter(found.contains)
    }

    private static func bare(_ token: String, in names: Set<String>) -> String? {
        if names.contains(token) { return token }
        for p in prefixes where token.hasPrefix(p) {
            let rest = String(token.dropFirst(p.count))
            if names.contains(rest) { return rest }
        }
        return nil
    }

    private static func table(_ entries: [(String, [HadithCollection])]) -> [String: [HadithCollection]] {
        Dictionary(uniqueKeysWithValues: entries.map { (TextNormalizer.normalize($0.0), $0.1) })
    }
}

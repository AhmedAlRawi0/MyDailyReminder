import Foundation

/// The user's settings. Stored as JSON through `SettingsStore`; widgets read the same file.
public struct Settings: Codable, Equatable, Sendable {
    /// Reader text size for the hadith faces, 0.8 to 2.0 (SPEC 5.2).
    public var textScale: Double
    /// Show the Arabic beside the translation in English and French.
    public var showArabic: Bool

    public static let textScaleRange: ClosedRange<Double> = 0.8...2.0
    public static let textScaleStep = 0.1
    public static let `default` = Settings(textScale: 1.0, showArabic: true)

    public init(textScale: Double, showArabic: Bool) {
        self.textScale = Self.clampedScale(textScale)
        self.showArabic = showArabic
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Settings.default
        self.init(textScale: (try? c.decode(Double.self, forKey: .textScale)) ?? d.textScale,
                  showArabic: (try? c.decode(Bool.self, forKey: .showArabic)) ?? d.showArabic)
    }

    /// Rounds to the step and clamps to the range, so stepping never drifts.
    public static func clampedScale(_ value: Double) -> Double {
        let stepped = (value / textScaleStep).rounded() * textScaleStep
        return min(max(stepped, textScaleRange.lowerBound), textScaleRange.upperBound)
    }
}

/// Reads and writes `settings.json` in a directory (the App Group container from milestone 3).
/// Writes are atomic; a missing or damaged file reads as the defaults.
public struct SettingsStore: Sendable {
    public let url: URL

    public init(directory: URL) {
        url = directory.appendingPathComponent("settings.json")
    }

    public func load() -> Settings {
        guard let data = try? Data(contentsOf: url),
              let settings = try? JSONDecoder().decode(Settings.self, from: data) else { return .default }
        return settings
    }

    public func save(_ settings: Settings) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(settings).write(to: url, options: .atomic)
    }
}

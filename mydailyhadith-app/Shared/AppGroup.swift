import Foundation
import HadithCore

/// The App Group shared by the app and the widget (SPEC 7.3): settings live in its container.
enum AppGroup {
    static let identifier = "group.com.buildnest.mydailyhadith"

    static var directory: URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }

    static var settingsStore: SettingsStore { SettingsStore(directory: directory) }
}

/// The interface language. English until milestone 6, which follows the app's language.
enum InterfaceLanguage {
    static var current: ContentLanguage { .en }
}

/// Links into the app: the widget and notifications open the reader on a hadith.
enum DeepLink {
    static let scheme = "mydailyhadith"

    static func url(hadithID: Int) -> URL { URL(string: "\(scheme)://hadith/\(hadithID)")! }

    static func hadithID(from url: URL) -> Int? {
        guard url.scheme == scheme, url.host() == "hadith" else { return nil }
        return Int(url.lastPathComponent)
    }
}

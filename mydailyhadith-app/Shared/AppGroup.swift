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

/// The interface language (SPEC 5.9): the app's own language, as iOS resolves it from the
/// per-app language in the Settings app or the phone's languages. Anything else falls back to English.
enum InterfaceLanguage {
    static var current: ContentLanguage {
        switch Bundle.main.preferredLocalizations.first.map({ String($0.prefix(2)) }) {
        case "ar": .ar
        case "fr": .fr
        default: .en
        }
    }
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

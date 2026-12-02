import Foundation
import HadithCore
import Observation
import WidgetKit

/// App state: the database, the day, the daily order in the interface language, and settings.
@MainActor
@Observable
final class AppModel {
    private(set) var loadError: String?
    private(set) var dayNumber: Int
    private(set) var settings: Settings
    private(set) var dailyPick = DailyPick(order: [], available: { _ in true })
    /// The interface language (milestone 6 follows the app's language).
    let interfaceLanguage: ContentLanguage = InterfaceLanguage.current

    @ObservationIgnored private var database: HadithDatabase?
    @ObservationIgnored private let settingsStore: SettingsStore
    @ObservationIgnored private var cache: [Int: HadithRecord] = [:]
    @ObservationIgnored private var topicCache: [Int: [Topic]] = [:]

    init() {
        settingsStore = AppGroup.settingsStore
        settings = settingsStore.load()
        dayNumber = Self.dayNumber(for: .now)
        do {
            let db = try HadithDatabase.bundled()
            database = db
            let french = db.frenchIDs()
            let language = interfaceLanguage
            dailyPick = DailyPick(order: db.dailyOrder(), available: { language != .fr || french.contains($0) })
        } catch {
            loadError = String(describing: error)
        }
    }

    /// Days since 1 January 2027 for the device's local date.
    static func dayNumber(for date: Date, timeZone: TimeZone = .current) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return DailyOrder.dayNumber(year: c.year!, month: c.month!, day: c.day!)
    }

    func refreshDay() {
        let now = Self.dayNumber(for: .now)
        if now != dayNumber { dayNumber = now }
    }

    func hadith(_ id: Int) -> HadithRecord? {
        if let r = cache[id] { return r }
        let r = database?.hadith(id: id)
        cache[id] = r
        return r
    }

    func topics(of id: Int) -> [Topic] {
        if let t = topicCache[id] { return t }
        let t = database?.topics(of: id) ?? []
        topicCache[id] = t
        return t
    }

    /// Whether the Arabic shows beside the translation. The Arabic interface always shows it.
    var showsArabic: Bool { interfaceLanguage == .ar || settings.showArabic }

    func updateSettings(_ change: (inout Settings) -> Void) {
        var s = settings
        change(&s)
        s = s.normalized()
        guard s != settings else { return }
        let reminderChanged = s.reminderEnabled != settings.reminderEnabled || s.reminderMinutes != settings.reminderMinutes
        settings = s
        try? settingsStore.save(s)
        WidgetCenter.shared.reloadAllTimelines()
        if reminderChanged { Task { await ReminderScheduler.reschedule(self) } }
    }

    /// Route to the reader for a hadith opened from the widget or a notification.
    func route(toHadith id: Int) -> ReaderRoute {
        let ids = dailyPick.order
        if let i = ids.firstIndex(of: id) { return ReaderRoute(ids: ids, index: i) }
        return ReaderRoute(ids: [id], index: 0)
    }
}

import Foundation
import HadithCore
import Observation
import SwiftUI
import UIKit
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
    let interfaceLanguage: ContentLanguage

    @ObservationIgnored private var database: HadithDatabase?
    /// The user's saved hadiths, folders and notes (SPEC 5.4), kept apart from the hadith data.
    private(set) var saved: SavedLibrary
    /// A short confirmation shown over the app, such as after copying.
    private(set) var toast: String?
    @ObservationIgnored private let savedStore: SavedStore
    @ObservationIgnored private var toastTask: Task<Void, Never>?
    @ObservationIgnored private var shareScales: [String: Double?] = [:]
    /// Search state, shared so the reader's topic tags and topic pages can set its filters.
    private(set) var search: SearchModel?
    /// Position of each hadith in the daily order, for ranking search results.
    @ObservationIgnored private(set) var dailyPositions: [Int: Int] = [:]
    @ObservationIgnored private var topicNodes: [TopicNode]?
    @ObservationIgnored private let settingsStore: SettingsStore
    @ObservationIgnored private var cache: [Int: HadithRecord] = [:]
    @ObservationIgnored private var topicCache: [Int: [Topic]] = [:]

    init(
        interfaceLanguage: ContentLanguage = InterfaceLanguage.current,
        settingsStore: SettingsStore = AppGroup.settingsStore,
        savedStore: SavedStore = SavedStore(directory: AppGroup.directory)
    ) {
        self.interfaceLanguage = interfaceLanguage
        self.settingsStore = settingsStore
        self.savedStore = savedStore
        saved = savedStore.load()
        settings = settingsStore.load()
        dayNumber = Self.dayNumber(for: .now)
        do {
            let db = try HadithDatabase.bundled()
            database = db
            let french = db.frenchIDs()
            let language = interfaceLanguage
            let order = db.dailyOrder()
            dailyPick = DailyPick(order: order, available: { language != .fr || french.contains($0) })
            dailyPositions = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($0.element, $0.offset) })
        } catch {
            loadError = String(describing: error)
        }
        if let database { search = SearchModel(app: self, database: database) }
    }

    // MARK: Saved (SPEC 5.4)

    func updateSaved(_ change: (inout SavedLibrary) -> Void) {
        var library = saved
        change(&library)
        guard library != saved else { return }
        saved = library
        try? savedStore.save(library)
    }

    // MARK: Copy and share (SPEC 5.5)

    /// The plain text "Copy with reference" puts on the clipboard, in the interface language.
    func referenceText(for record: HadithRecord) -> String {
        let translation = record.translation(for: interfaceLanguage)
        let source = translation?.fields ?? record.arabic
        return ReferenceText.copy(arabic: record.arabic?.hadithText, translation: translation?.fields.hadithText,
                                  grade: source?.grade ?? "", takhrij: source?.takhrij ?? "",
                                  link: record.sourceLink(for: interfaceLanguage))
    }

    func copy(_ record: HadithRecord) {
        UIPasteboard.general.string = referenceText(for: record)
        showToast(String(localized: "Copied with reference"))
    }

    func showToast(_ text: String) {
        toast = text
        UIAccessibility.post(notification: .announcement, argument: text)
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.8))
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }

    /// The text scale at which the share image holds the whole hadith, or nil when it cannot (SPEC 5.5).
    func shareImageScale(for record: HadithRecord) -> Double? {
        let key = "\(record.id)-\(interfaceLanguage.rawValue)-\(showsArabic)"
        if let cached = shareScales[key] { return cached }
        let scale = ShareImageRule.scale { s in Double(ShareCard.render(record: record, app: self, scale: s, pixelScale: 1)?.size.height ?? .infinity) }
        shareScales[key] = scale
        return scale
    }

    // MARK: About

    func sourceMeta(_ key: String) -> String? { database?.meta(key) }

    var appVersion: String {
        let info = Bundle.main.infoDictionary ?? [:]
        return "\(info["CFBundleShortVersionString"] as? String ?? "?") (\(info["CFBundleVersion"] as? String ?? "?"))"
    }

    // MARK: Topics

    /// HadeethEnc's topic tree, loaded once.
    var topics: [TopicNode] {
        if let t = topicNodes { return t }
        let t = database?.topicTree() ?? []
        topicNodes = t
        return t
    }

    func topic(_ id: Int) -> TopicNode? { topics.first { $0.id == id } }

    func subtopics(of id: Int?) -> [TopicNode] { topics.filter { $0.parentID == id } }

    var requiredTranslation: ContentLanguage? { settings.requiredTranslation(for: interfaceLanguage) }

    func topicMatches(_ id: Int, requiring language: ContentLanguage?) -> TranslationMatches {
        guard let database else { return TranslationMatches([], available: nil) }
        return database.translationMatches(database.ids(topic: id), requiring: language)
    }

    func summaries(_ ids: [Int]) -> [Int: HadithSummary] {
        database?.summaries(ids, languages: ContentLanguage.allCases) ?? [:]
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
        let translationFilterChanged = s.translatedHadithsOnly != settings.translatedHadithsOnly
        var widgetSettings = s
        widgetSettings.translatedHadithsOnly = settings.translatedHadithsOnly
        let widgetChanged = widgetSettings != settings
        settings = s
        try? settingsStore.save(s)
        if translationFilterChanged { search?.resetTranslationOverride() }
        if widgetChanged { WidgetCenter.shared.reloadAllTimelines() }
        if reminderChanged { Task { await ReminderScheduler.reschedule(self) } }
    }

    /// Route to the reader for a hadith opened from the widget or a notification.
    func route(toHadith id: Int) -> AppRoute {
        let ids = dailyPick.order
        if let i = ids.firstIndex(of: id) { return .reader(ReaderRoute(ids: ids, index: i)) }
        return .reader(ReaderRoute(ids: [id], index: 0))
    }
}

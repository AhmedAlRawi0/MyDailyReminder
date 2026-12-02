/// Which hadith a widget size shows on a day (SPEC 5.6): today's hadith when its titles fit that
/// size whole; otherwise the fitting hadith at the day's position in that size's own pool, so the
/// widget still changes every day. Nothing is ever cut to fit.
public struct WidgetPick: Sendable {
    public let daily: DailyPick
    /// Hadiths whose titles fit this size, in daily order.
    public let fitting: [Int]
    private let fittingSet: Set<Int>

    public init(daily: DailyPick, fitting: [Int]) {
        self.daily = daily
        self.fitting = fitting
        fittingSet = Set(fitting)
    }

    public func hadithID(dayNumber: Int) -> Int? {
        if let today = daily.hadithID(dayNumber: dayNumber), fittingSet.contains(today) { return today }
        return DailyOrder.index(dayNumber: dayNumber, count: fitting.count).map { fitting[$0] }
    }
}

/// The daily reminder's text (SPEC 5.7): the day's title as the body when it is at most 110
/// characters (Unicode scalars), otherwise no body, so a notification never shows a cut title.
public enum ReminderText {
    public static let maxBodyLength = 110

    public static func body(forTitle title: String) -> String? {
        DisplayText.hasContent(title) && title.unicodeScalars.count <= maxBodyLength ? title : nil
    }
}

/// Which hadith a day shows in a language (SPEC 5.1): the daily order, keeping only
/// hadiths that exist in that language, indexed by the day number.
public struct DailyPick: Sendable {
    public let order: [Int]

    public init(order: [Int], available: (Int) -> Bool) {
        self.order = order.filter(available)
    }

    public func hadithID(dayNumber: Int) -> Int? {
        DailyOrder.index(dayNumber: dayNumber, count: order.count).map { order[$0] }
    }
}

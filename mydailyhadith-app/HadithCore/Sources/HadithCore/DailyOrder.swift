/// The daily hadith (SPEC 5.1): a calendar day number, a fixed shuffled order, and the
/// rule for extending that order when the data changes. Pure integer arithmetic, so
/// every platform agrees.
public enum DailyOrder {
    /// Seed for the first shuffle; later appends add the number of hadiths already kept.
    public static let baseSeed: UInt64 = 20270101

    /// Days since 1 January 2027 for a proleptic Gregorian date; negative before it.
    public static func dayNumber(year: Int, month: Int, day: Int) -> Int {
        daysFromCivil(year, month, day) - daysFromCivil(2027, 1, 1)
    }

    /// Position in an order of `count` hadiths for a day number; nil for an empty order.
    public static func index(dayNumber: Int, count: Int) -> Int? {
        guard count > 0 else { return nil }
        let r = dayNumber % count
        return r < 0 ? r + count : r
    }

    /// Fisher–Yates with SplitMix64.
    public static func shuffled(_ ids: [Int], seed: UInt64) -> [Int] {
        var a = ids
        var rng = SplitMix64(seed: seed)
        var i = a.count - 1
        while i > 0 {
            let j = Int(rng.next() % UInt64(i + 1))
            a.swapAt(i, j)
            i -= 1
        }
        return a
    }

    /// Keeps the existing order (minus hadiths that left the pool) and appends the new
    /// ones, sorted by id and then shuffled, so days already shown keep their hadith.
    public static func updated(existing: [Int], pool: Set<Int>) -> [Int] {
        let kept = existing.filter { pool.contains($0) }
        let new = pool.subtracting(kept).sorted()
        return kept + shuffled(new, seed: baseSeed &+ UInt64(kept.count))
    }

    // Howard Hinnant's days_from_civil.
    static func daysFromCivil(_ year: Int, _ month: Int, _ day: Int) -> Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = month > 2 ? month - 3 : month + 9
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146097 + doe - 719468
    }
}

public struct SplitMix64: Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

import HadithCore
import SwiftUI
import WidgetKit

@main
struct MyDailyHadithWidgets: WidgetBundle {
    var body: some Widget { TodayHadithWidget() }
}

/// Today's hadith on the Home Screen and Lock Screen (SPEC 5.6).
struct TodayHadithWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodayHadith", provider: Provider()) { entry in
            EntryView(entry: entry)
        }
        .configurationDisplayName(Text("Today's hadith"))
        .description(Text("The day's hadith from MyDailyHadith."))
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
    }
}

struct Entry: TimelineEntry {
    let date: Date
    let dayNumber: Int
}

/// One entry per local day, starting at each midnight, a week ahead.
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { entry(for: .now) }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(entry(for: .now)) }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let today = calendar.startOfDay(for: .now)
        let entries = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
            .map { entry(for: $0 == today ? .now : $0) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func entry(for date: Date) -> Entry {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return Entry(date: date, dayNumber: DailyOrder.dayNumber(year: c.year!, month: c.month!, day: c.day!))
    }
}

struct EntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    var body: some View {
        let kind: WidgetKind = switch family {
        case .systemMedium: .medium
        case .systemLarge: .large
        case .accessoryRectangular: .rectangular
        default: .small
        }
        if let content = WidgetPoolStore.bundled?.content(kind: kind, language: InterfaceLanguage.current, dayNumber: entry.dayNumber) {
            HadithWidgetView(content: content)
                .widgetURL(DeepLink.url(hadithID: content.id))
                .containerBackground(for: .widget) { kind == .rectangular ? Color.clear : MDHColor.paper }
        } else {
            DaraMark(isOpen: true)
                .containerBackground(for: .widget) { MDHColor.paper }
        }
    }
}

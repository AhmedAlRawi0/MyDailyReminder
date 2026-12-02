import HadithCore
import SwiftUI

/// Today (SPEC 5.1): the day's hadith, with Previous and Next stepping through the daily order.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var textSize
    /// Days away from today; stepping does not change what the widget shows.
    @State private var offset = 0

    var body: some View {
        let day = model.dayNumber + offset
        let record = model.dailyPick.hadithID(dayNumber: day).flatMap(model.hadith)
        let paired = !textSize.isAccessibilitySize && model.showsArabic && record?.arabic != nil
            && record?.translation(for: model.interfaceLanguage) != nil
        ScrollView {
            VStack(alignment: .leading, spacing: MDHSpacing.space5) {
                Text("Today")
                    .mdhText(.display)
                    .foregroundStyle(MDHColor.ink)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, MDHSpacing.space4)

                if let record {
                    HadithCard(record: record, date: date(for: offset), isToday: offset == 0, route: route(to: record.id))
                } else {
                    ContentUnavailableView("No hadith for this day", systemImage: "book.closed")
                }

                StepButtons(
                    previous: { withAnimation(.easeInOut(duration: 0.25)) { offset -= 1 } },
                    next: { withAnimation(.easeInOut(duration: 0.25)) { offset += 1 } },
                    nextLabel: "Next hadith")

                if offset != 0 {
                    Button("Back to today") { withAnimation(.easeInOut(duration: 0.25)) { offset = 0 } }
                        .buttonStyle(QuietButtonStyle())
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, MDHSpacing.space4)
            .padding(.bottom, MDHSpacing.space6)
            .frame(maxWidth: paired ? ReadingMeasure.spread : ReadingMeasure.single)
            .frame(maxWidth: .infinity)
        }
        .background(MDHColor.paper)
        .toolbar(.hidden, for: .navigationBar)

        .onChange(of: model.dayNumber) { offset = 0 }
    }

    private func date(for offset: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: offset, to: .now) ?? .now
    }

    private func route(to id: Int) -> AppRoute {
        let ids = model.dailyPick.order
        return .reader(ReaderRoute(ids: ids, index: ids.firstIndex(of: id) ?? 0))
    }
}

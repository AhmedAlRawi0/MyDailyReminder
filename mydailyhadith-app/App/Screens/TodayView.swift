import HadithCore
import SwiftUI

/// Today (SPEC 5.1): the day's hadith, with Previous and Next stepping through the daily order.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    /// Days away from today; stepping does not change what the widget shows.
    @State private var offset = 0

    var body: some View {
        let day = model.dayNumber + offset
        ScrollView {
            VStack(alignment: .leading, spacing: MDHSpacing.space5) {
                Text("Today")
                    .mdhText(.display)
                    .foregroundStyle(MDHColor.ink)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, MDHSpacing.space4)

                if let id = model.dailyPick.hadithID(dayNumber: day), let record = model.hadith(id) {
                    NavigationLink(value: route(to: id)) {
                        HadithCard(record: record, date: date(for: offset), isToday: offset == 0)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text("Opens the hadith with its explanation"))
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
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(MDHColor.paper)
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: model.dayNumber) { offset = 0 }
    }

    private func date(for offset: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: offset, to: .now) ?? .now
    }

    private func route(to id: Int) -> ReaderRoute {
        let ids = model.dailyPick.order
        return ReaderRoute(ids: ids, index: ids.firstIndex(of: id) ?? 0)
    }
}

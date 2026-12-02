import HadithCore
import SwiftUI

/// The daily reminder: on or off, and its time (SPEC 5.7). Moves into Settings in milestone 6.
struct ReminderSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var permissionDenied = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: MDHSpacing.space5) {
                Toggle(isOn: Binding(get: { model.settings.reminderEnabled }, set: setEnabled)) {
                    Text("Remind me each day").mdhText(.headline)
                }
                DatePicker(selection: time, displayedComponents: .hourAndMinute) {
                    Text("Time").mdhText(.body)
                }
                .disabled(!model.settings.reminderEnabled)

                Text("A notification at this time each day with the day's hadith.")
                    .mdhText(.body)
                    .foregroundStyle(MDHColor.inkMuted)

                if permissionDenied {
                    VStack(alignment: .leading, spacing: MDHSpacing.space2) {
                        Text("Notifications are off for MyDailyHadith. You can turn them on in Settings.")
                            .mdhText(.body)
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                        }
                        .buttonStyle(QuietButtonStyle())
                    }
                }
                Spacer()
            }
            .foregroundStyle(MDHColor.ink)
            .padding(MDHSpacing.space4)
            .background(MDHColor.paper)
            .navigationTitle(Text("Daily reminder"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium])
    }

    private func setEnabled(_ on: Bool) {
        guard on else { model.updateSettings { $0.reminderEnabled = false }; return }
        Task {
            if await ReminderScheduler.requestPermission() {
                permissionDenied = false
                model.updateSettings { $0.reminderEnabled = true }
            } else {
                permissionDenied = true
            }
        }
    }

    private var time: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: model.settings.reminderMinutes / 60,
                                      minute: model.settings.reminderMinutes % 60, second: 0, of: .now) ?? .now
            },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                model.updateSettings { $0.reminderMinutes = (c.hour ?? 7) * 60 + (c.minute ?? 0) }
            })
    }
}

import HadithCore
import SwiftUI

/// The daily reminder: on or off, and its time (SPEC 5.7). In Settings and onboarding.
struct ReminderControls: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var permissionDenied = false

    var body: some View {
        VStack(alignment: .leading, spacing: MDHSpacing.space3) {
            Toggle(isOn: Binding(get: { model.settings.reminderEnabled }, set: setEnabled)) {
                Text("Remind me each day").mdhText(.body)
            }
            .tint(MDHColor.lapis)
            if model.settings.reminderEnabled {
                DatePicker(selection: time, displayedComponents: .hourAndMinute) { Text("Time").mdhText(.body) }
            }
            if permissionDenied {
                Text("Notifications are off for MyDailyHadith. You can turn them on in Settings.")
                    .mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
                .buttonStyle(QuietButtonStyle())
            }
        }
        .foregroundStyle(MDHColor.ink)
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

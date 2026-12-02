import Foundation
import HadithCore
import UserNotifications

/// The daily reminder (SPEC 5.7): local notifications for the next 30 days, rescheduled whenever
/// the app opens or the reminder changes. Nothing is sent from a server.
@MainActor
enum ReminderScheduler {
    static let days = 30

    static func reschedule(_ model: AppModel) async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        let settings = model.settings
        guard settings.reminderEnabled else { return }
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let today = calendar.startOfDay(for: .now)
        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            var when = calendar.dateComponents([.year, .month, .day], from: day)
            when.hour = settings.reminderMinutes / 60
            when.minute = settings.reminderMinutes % 60
            guard let fire = calendar.date(from: when), fire > .now else { continue }
            let dayNumber = AppModel.dayNumber(for: day)
            guard let id = model.dailyPick.hadithID(dayNumber: dayNumber), let record = model.hadith(id) else { continue }

            let content = UNMutableNotificationContent()
            content.title = String(localized: "Today's hadith")
            let title = record.translation(for: model.interfaceLanguage)?.fields.title ?? record.arabic?.title ?? ""
            if let body = ReminderText.body(forTitle: title) { content.body = body }
            content.userInfo = ["hadithID": id]
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "daily-\(dayNumber)", content: content, trigger: trigger))
        }
    }

    /// Asks for permission when the user turns the reminder on. Returns whether notifications may be shown.
    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        case .denied: return false
        default: return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        }
    }
}

/// Opens the reader when a notification is tapped, including on a cold launch.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        guard let id = response.notification.request.content.userInfo["hadithID"] as? Int else { return }
        await MainActor.run { OpenRequests.shared.hadithID = id }
    }
}

/// A hadith the app was asked to open from outside: a notification or the widget.
@MainActor
@Observable
final class OpenRequests {
    static let shared = OpenRequests()
    var hadithID: Int?
}

import SwiftUI
import UserNotifications

@main
struct MyDailyHadithApp: App {
    @State private var model = AppModel()
    private let notifications = NotificationDelegate()

    init() {
        UNUserNotificationCenter.current().delegate = notifications
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
        }
    }
}

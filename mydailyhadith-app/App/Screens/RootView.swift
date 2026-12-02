import HadithCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var path: [ReaderRoute] = []

    var body: some View {
        Group {
            #if DEBUG
            if UserDefaults.standard.bool(forKey: "MDHWidgetGallery") {
                WidgetGallery(language: ContentLanguage(rawValue: UserDefaults.standard.string(forKey: "MDHGalleryLanguage") ?? "en") ?? .en)
            } else { content }
            #else
            content
            #endif
        }
        .tint(MDHColor.lapis)
        .modifier(RootLifecycle(path: $path))
    }

    @ViewBuilder private var content: some View {
        Group {
            if let error = model.loadError {
                ContentUnavailableView("The hadiths could not be loaded", systemImage: "exclamationmark.triangle",
                                       description: Text(verbatim: error))
            } else {
                NavigationStack(path: $path) {
                    TodayView()
                        .navigationDestination(for: ReaderRoute.self) { ReaderView(route: $0) }
                }
                #if DEBUG
                // Debug builds only: `-MDHOpenHadith <id>` opens the reader on that hadith, for screenshots.
                .onAppear {
                    let id = UserDefaults.standard.integer(forKey: "MDHOpenHadith")
                    if id > 0, path.isEmpty { path.append(ReaderRoute(ids: [id], index: 0)) }
                }
                #endif
            }
        }
    }
}

/// Day changes, reminders, and opening hadiths from the widget and notifications.
private struct RootLifecycle: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Binding var path: [ReaderRoute]

    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    model.refreshDay()
                    Task { await ReminderScheduler.reschedule(model) }
                }
            }
            .onOpenURL { url in
                if let id = DeepLink.hadithID(from: url) { open(id) }
            }
            .onChange(of: OpenRequests.shared.hadithID) { _, id in
                if let id { open(id); OpenRequests.shared.hadithID = nil }
            }
            .onAppear {
                if let id = OpenRequests.shared.hadithID { open(id); OpenRequests.shared.hadithID = nil }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                model.refreshDay()
            }
    }

    private func open(_ id: Int) {
        path = [model.route(toHadith: id)]
    }
}

/// Opens the reader on one hadith of a list it can swipe through.
struct ReaderRoute: Hashable {
    let ids: [Int]
    let index: Int
}

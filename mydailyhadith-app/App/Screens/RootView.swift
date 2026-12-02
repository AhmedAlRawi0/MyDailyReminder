import HadithCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var tab: AppTab = .today
    @State private var todayPath: [AppRoute] = []
    @State private var searchPath: [AppRoute] = []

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
        .modifier(RootLifecycle(tab: $tab, todayPath: $todayPath))
    }

    @ViewBuilder private var content: some View {
        Group {
            if let error = model.loadError {
                ContentUnavailableView("The hadiths could not be loaded", systemImage: "exclamationmark.triangle",
                                       description: Text(verbatim: error))
            } else {
                TabView(selection: $tab) {
                    NavigationStack(path: $todayPath) {
                        TodayView().appDestinations(searchPath: $searchPath, tab: $tab)
                    }
                    .tabItem { Label("Today", systemImage: "sun.horizon") }
                    .tag(AppTab.today)

                    NavigationStack(path: $searchPath) {
                        SearchView().appDestinations(searchPath: $searchPath, tab: $tab)
                    }
                    .tabItem { Label("Search", systemImage: "magnifyingglass") }
                    .tag(AppTab.search)
                }
                #if DEBUG
                // Debug builds only, for screenshots: `-MDHOpenHadith <id>` opens the reader on a hadith;
                // `-MDHSearch <text>` opens Search with that text; `-MDHOpenTopic <id>` opens a topic.
                .onAppear {
                    let d = UserDefaults.standard
                    let id = d.integer(forKey: "MDHOpenHadith")
                    if id > 0, todayPath.isEmpty { todayPath.append(.reader(ReaderRoute(ids: [id], index: 0))) }
                    if let text = d.string(forKey: "MDHSearch") { tab = .search; model.search?.text = text; model.search?.run() }
                    let topic = d.integer(forKey: "MDHOpenTopic")
                    if topic > 0 { tab = .search; searchPath = [.topic(topic)] }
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
    @Binding var tab: AppTab
    @Binding var todayPath: [AppRoute]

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
        tab = .today
        todayPath = [model.route(toHadith: id)]
    }
}

enum AppTab: Hashable { case today, search }

/// Where a navigation stack can go: the reader, or a HadeethEnc topic.
enum AppRoute: Hashable {
    case reader(ReaderRoute)
    case topic(Int)
}

/// Opens the reader on one hadith of a list it can swipe through.
struct ReaderRoute: Hashable {
    let ids: [Int]
    let index: Int
}

extension View {
    /// The destinations every tab's stack can push.
    func appDestinations(searchPath: Binding<[AppRoute]>, tab: Binding<AppTab>) -> some View {
        navigationDestination(for: AppRoute.self) { route in
            switch route {
            case .reader(let r): ReaderView(route: r)
            case .topic(let id): TopicView(topicID: id, searchPath: searchPath, tab: tab)
            }
        }
    }
}

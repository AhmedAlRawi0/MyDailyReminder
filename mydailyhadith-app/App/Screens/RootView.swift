import HadithCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var tab: AppTab = .today
    @State private var todayPath: [AppRoute] = []
    @State private var searchPath: [AppRoute] = []
    @State private var savedPath: [AppRoute] = []
    @State private var quranFullScreen = false
    @AppStorage("quran.appearance") private var quranAppearance: Settings.Appearance = .system
    /// Debug screenshots only: set when Start is tapped, so a forced onboarding can still close.
    @State private var startedThisRun = false
    #if DEBUG
    @State private var openedQuranFullScreenForScreenshot = false
    #endif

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
        .preferredColorScheme(colorScheme)
        .modifier(RootLifecycle(tab: $tab, todayPath: $todayPath))
        .onChange(of: tab) { if tab != .quran { quranFullScreen = false } }
        #if DEBUG
        .onAppear {
            if !openedQuranFullScreenForScreenshot && UserDefaults.standard.bool(forKey: "MDHQuranFullScreen") {
                openedQuranFullScreenForScreenshot = true
                tab = .quran
                quranFullScreen = true
            }
        }
        #endif
    }

    @ViewBuilder private var navigation: some View {
        if #available(iOS 18, *) {
            TabView(selection: $tab) {
                Tab("Today", systemImage: "sun.horizon", value: AppTab.today) { today }
                Tab("Qur’an", systemImage: "book", value: AppTab.quran) { quran }
                Tab("Search", systemImage: "magnifyingglass", value: AppTab.search) { search }
                Tab("Saved", systemImage: "bookmark", value: AppTab.saved) { saved }
                Tab("Settings", systemImage: "gearshape", value: AppTab.settings) { settings }
            }
            .tabViewStyle(.sidebarAdaptable)
        } else {
            TabView(selection: $tab) {
                today.tabItem { Label("Today", systemImage: "sun.horizon") }.tag(AppTab.today)
                quran.tabItem { Label("Qur’an", systemImage: "book") }.tag(AppTab.quran)
                search.tabItem { Label("Search", systemImage: "magnifyingglass") }.tag(AppTab.search)
                saved.tabItem { Label("Saved", systemImage: "bookmark") }.tag(AppTab.saved)
                settings.tabItem { Label("Settings", systemImage: "gearshape") }.tag(AppTab.settings)
            }
        }
    }

    private var today: some View {
        NavigationStack(path: $todayPath) {
            TodayView().appDestinations(searchPath: $searchPath, tab: $tab)
        }
    }

    private var search: some View {
        LibraryNavigation(path: $searchPath, searchPath: $searchPath, tab: $tab, library: SearchView())
    }

    private var saved: some View {
        LibraryNavigation(path: $savedPath, searchPath: $searchPath, tab: $tab, library: SavedView())
    }

    private var settings: some View { NavigationStack { SettingsView() } }

    private var quran: some View {
        QuranReader(fullScreen: false, appearance: $quranAppearance) { quranFullScreen = true }
    }

    private var colorScheme: ColorScheme? {
        let appearance = tab == .quran && quranAppearance != .system ? quranAppearance : model.settings.appearance
        return switch appearance {
        case .system: nil
        case .day: .light
        case .night: .dark
        }
    }

    private var showsOnboarding: Bool {
        #if DEBUG
        // Screenshots: `-MDHOnboarding YES` shows it until Start is tapped; `-MDHOnboarding NO` skips it.
        if UserDefaults.standard.object(forKey: "MDHOnboarding") != nil {
            return UserDefaults.standard.bool(forKey: "MDHOnboarding") && !startedThisRun
        }
        #endif
        return !model.settings.onboardingCompleted
    }

    @ViewBuilder private var content: some View {
        Group {
            if quranFullScreen {
                QuranReader(fullScreen: true, appearance: $quranAppearance) { quranFullScreen = false }
                    .statusBarHidden(true)
                    .persistentSystemOverlays(.hidden)
            } else if let error = model.loadError {
                ContentUnavailableView("The hadiths could not be loaded", systemImage: "exclamationmark.triangle",
                                       description: Text(verbatim: error))
            } else {
                navigation
                .fullScreenCover(isPresented: Binding(get: { showsOnboarding }, set: { _ in })) { OnboardingView() }
                .onChange(of: model.settings.onboardingCompleted) { _, done in if done { startedThisRun = true } }
                .overlay(alignment: .top) { Toast() }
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
                    // `-MDHSeedSaved YES` saves two hadiths, one with a note, in a sample folder; `-MDHTab saved`.
                    if d.bool(forKey: "MDHSeedSaved") {
                        model.updateSaved { lib in
                            lib.setNote("Read this with the family on Friday.", for: 5346)
                            if let f = lib.createFolder(named: "Kindness") { lib.setHadith(5439, inFolder: f, true) }
                        }
                    }
                    if d.string(forKey: "MDHTab") == "saved" { tab = .saved }
                    if d.string(forKey: "MDHTab") == "quran" { tab = .quran }
                    if d.string(forKey: "MDHTab") == "settings" { tab = .settings }
                    // `-MDHRenderShare <id>` writes that hadith's share image to Documents/share-<id>.png.
                    let share = d.integer(forKey: "MDHRenderShare")
                    if share > 0, let r = model.hadith(share), let scale = model.shareImageScale(for: r),
                       let png = ShareCard.render(record: r, app: model, scale: scale, pixelScale: 3)?.pngData() {
                        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("share-\(share).png")
                        try? png.write(to: url)
                    }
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

enum AppTab: Hashable { case today, quran, search, saved, settings }

/// Where a navigation stack can go: the reader, or a HadeethEnc topic.
enum AppRoute: Hashable {
    case reader(ReaderRoute)
    case topic(Int)
    case folder(UUID)
}

/// Opens the reader on one hadith of a list it can swipe through.
struct ReaderRoute: Hashable {
    let ids: [Int]
    let index: Int
}

extension View {
    /// The destinations every tab's stack can push.
    func appDestinations(searchPath: Binding<[AppRoute]>, tab: Binding<AppTab>,
                         position: ((ReaderRoute) -> Binding<Int>)? = nil, keepsTabs: Bool = false) -> some View {
        navigationDestination(for: AppRoute.self) { route in
            switch route {
            case .reader(let r): ReaderView(route: r, position: position?(r), keepsTabs: keepsTabs)
            case .topic(let id): TopicView(topicID: id, searchPath: searchPath, tab: tab)
            case .folder(let id): FolderView(folderID: id)
            }
        }
    }
}

/// A short confirmation over the app (DESIGN.md 9: quiet, a fade).
private struct Toast: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let text = model.toast {
            Text(verbatim: text)
                .mdhText(.label)
                .foregroundStyle(MDHColor.paper)
                .padding(.horizontal, MDHSpacing.space4)
                .padding(.vertical, MDHSpacing.space2)
                .background(MDHColor.ink, in: Capsule())
                .padding(.top, MDHSpacing.space2)
                .transition(.opacity)
                .accessibilityHidden(true)  // announced by AppModel.showToast
        }
    }
}

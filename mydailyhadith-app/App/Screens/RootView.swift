import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var path: [ReaderRoute] = []

    var body: some View {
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
        .tint(MDHColor.lapis)
        .onChange(of: scenePhase) { _, phase in if phase == .active { model.refreshDay() } }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            model.refreshDay()
        }
    }
}

/// Opens the reader on one hadith of a list it can swipe through.
struct ReaderRoute: Hashable {
    let ids: [Int]
    let index: Int
}

import SwiftUI

/// Search and Saved share a route path across compact and expanded windows. On a wide
/// window the first reader route and its descendants move beside the browsable list.
struct LibraryNavigation<Library: View>: View {
    @Environment(\.dynamicTypeSize) private var textSize
    @Binding var path: [AppRoute]
    @Binding var searchPath: [AppRoute]
    @Binding var tab: AppTab
    let library: Library
    @State private var readerPositions: [ReaderRoute: Int] = [:]

    var body: some View {
        GeometryReader { window in
            let split = window.size.width >= ReadingMeasure.librarySplit && !textSize.isAccessibilitySize
            let leadingWidth = split ? min(400, window.size.width * 0.36) : window.size.width
            HStack(spacing: 0) {
                NavigationStack(path: leadingPath(split: split)) {
                    library.appDestinations(searchPath: $searchPath, tab: $tab, position: position)
                }
                .environment(\.selectedLibraryHadith, split ? selectedHadith : nil)
                .frame(width: leadingWidth)

                if split {
                    Divider().overlay(MDHColor.hairline)
                    detail
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(MDHColor.paper)
                }
            }
        }
        .onChange(of: path) { _, updated in
            let activeReaders = Set(updated.compactMap(\.reader))
            readerPositions = readerPositions.filter { activeReaders.contains($0.key) }
        }
    }

    private var readerStart: Int? { path.firstIndex { $0.reader != nil } }

    private var selectedHadith: Int? {
        guard let reader = path.last?.reader else { return nil }
        let index = readerPositions[reader] ?? reader.index
        return reader.ids.indices.contains(index) ? reader.ids[index] : nil
    }

    private func leadingPath(split: Bool) -> Binding<[AppRoute]> {
        guard split else { return $path }
        return Binding(
            get: { Array(path.prefix(readerStart ?? path.count)) },
            set: { routes in
                if routes != Array(path.prefix(readerStart ?? path.count)) { path = routes }
            }
        )
    }

    @ViewBuilder private var detail: some View {
        if let start = readerStart, let route = path[start].reader {
            NavigationStack(path: Binding(
                get: { Array(path.dropFirst(start + 1)) },
                set: { routes in
                    guard path.indices.contains(start), path[start].reader == route else { return }
                    path = Array(path.prefix(start + 1)) + routes
                }
            )) {
                ReaderView(route: route, position: position(route), keepsTabs: true)
                    .id(route)
                    .appDestinations(searchPath: $searchPath, tab: $tab, position: position, keepsTabs: true)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button { path = Array(path.prefix(start)) } label: {
                                Label("Close reader", systemImage: "xmark")
                            }
                        }
                    }
            }
        } else {
            ContentUnavailableView("Select a hadith to read", systemImage: "book.closed")
                .foregroundStyle(MDHColor.inkMuted)
        }
    }

    private func position(_ route: ReaderRoute) -> Binding<Int> {
        Binding(get: { readerPositions[route] ?? route.index }, set: { readerPositions[route] = $0 })
    }
}

private extension AppRoute {
    var reader: ReaderRoute? {
        if case .reader(let route) = self { route } else { nil }
    }
}

extension EnvironmentValues {
    @Entry var selectedLibraryHadith: Int?
}

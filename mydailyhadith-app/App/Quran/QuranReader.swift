import HadithCore
import SwiftUI
import UIKit

struct QuranReader: View {
    let fullScreen: Bool
    let toggleFullScreen: () -> Void
    @AppStorage("quran.ayah") private var position = 0
    @Binding var appearance: Settings.Appearance
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var sheet: QuranSheet?

    init(fullScreen: Bool, appearance: Binding<Settings.Appearance>, toggleFullScreen: @escaping () -> Void) {
        self.fullScreen = fullScreen
        self.toggleFullScreen = toggleFullScreen
        _appearance = appearance
    }

    var body: some View {
        GeometryReader { geometry in
            let portrait = geometry.size.height >= geometry.size.width
            let wide = geometry.size.width >= 2 * ReadingMeasure.minimumPassage + MDHSpacing.space3
            let edition = QuranAssets.edition
            Group {
                if let edition, QuranAssets.vectors != nil {
                    let paging = QuranPaging(pageCount: edition.pages.count,
                                             spreads: wide && !portrait && !textSize.isAccessibilitySize && !voiceOver)
                    reader(edition: edition, paging: paging, showsLeafEdge: !wide)
                } else {
                    ContentUnavailableView("The Qur’an could not be loaded", systemImage: "book.closed")
                }
            }
        }
        .background { MDHColor.paper.ignoresSafeArea() }
        .toolbar(fullScreen ? .hidden : .visible, for: .tabBar)
    }

    private func reader(edition: QuranEdition, paging: QuranPaging, showsLeafEdge: Bool) -> some View {
        let page = edition.page(at: position)
        let group = paging.group(for: page)
        return VStack(spacing: 0) {
            if !fullScreen { header(page: page, total: edition.pages.count) }

            QuranPager(edition: edition, paging: paging, fullScreen: fullScreen,
                       showsLeafEdge: showsLeafEdge,
                       position: $position) {
                if !voiceOver { toggleFullScreen() }
            }
                .id(paging.spreads)
                .accessibilityAction(named: fullScreen ? Text("Exit full screen") : Text("Full screen")) {
                    toggleFullScreen()
                }
                .accessibilityActions {
                    if group > 0 {
                        Button("Previous") { position = edition.pages[paging.pages(in: group - 1).lowerBound] }
                    }
                    if group + 1 < paging.count {
                        Button("Next") { position = edition.pages[paging.pages(in: group + 1).lowerBound] }
                    }
                }
        }
        .sheet(item: $sheet) {
            switch $0 {
            case .contents:
                QuranContents(edition: edition) { position = $0; sheet = nil }
            case .options:
                options
            }
        }
        .onAppear {
            if !edition.ayahs.indices.contains(position) { position = 0 }
        }
    }

    private func header(page: Int, total: Int) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack { pageTitle(page, total); Spacer(); actions }
            VStack(alignment: .leading, spacing: MDHSpacing.space1) { pageTitle(page, total); actions }
        }
        .padding(.horizontal, MDHSpacing.space4)
        .padding(.vertical, MDHSpacing.space1)
        .background(MDHColor.paper)
    }

    private func pageTitle(_ page: Int, _ total: Int) -> some View {
        VStack(alignment: .leading, spacing: MDHSpacing.space1) {
            Text("Qur’an").mdhText(.title).accessibilityAddTraits(.isHeader)
            Text("Page \(page + 1) of \(total)").mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
        }
        .foregroundStyle(MDHColor.ink)
    }

    private var actions: some View {
        HStack(spacing: MDHSpacing.space1) {
            action("Contents", icon: "list.bullet") { sheet = .contents }
            action("Reading options", icon: "circle.lefthalf.filled") { sheet = .options }
        }
    }

    private func action(_ title: LocalizedStringKey, icon: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Image(systemName: icon)
                .frame(minWidth: MDHSize.targetMin, minHeight: MDHSize.targetMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(MDHColor.lapis)
        .accessibilityLabel(Text(title))
    }

    private var options: some View {
        NavigationStack {
            Form {
                Picker("Appearance", selection: $appearance) {
                    Text("Match app").tag(Settings.Appearance.system)
                    Text("Day").tag(Settings.Appearance.day)
                    Text("Night").tag(Settings.Appearance.night)
                }
                .pickerStyle(.inline)
                Section {
                    Link("Uthmani text from Tanzil", destination: URL(string: "https://tanzil.net/docs/uthmani")!)
                    Link("Madani page layout from Quran.ws",
                         destination: URL(string: "https://github.com/quran-ws/quran-svg-elements/releases/tag/v2.0.0")!)
                    Link("Madani artwork from the King Fahd Complex",
                         destination: URL(string: "https://qurancomplex.gov.sa/mushaf-printing")!)
                } header: { Text("Qur’an sources") }
            }
            .navigationTitle("Reading options")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { sheet = nil } } }
        }
    }
}

private enum QuranSheet: String, Identifiable {
    case contents, options
    var id: Self { self }
}

private struct QuranPager: View {
    let edition: QuranEdition
    let paging: QuranPaging
    let fullScreen: Bool
    let showsLeafEdge: Bool
    @Binding var position: Int
    let tap: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var selection: Int?
    @State private var zoomedPage: Int?

    var body: some View {
        Group {
            if !reduceMotion && !voiceOver {
                let current = paging.group(for: edition.page(at: position))
                let first = paging.pages(in: current).lowerBound
                QuranBookCurl(selected: first, count: edition.pages.count, facing: paging.spreads,
                              zoomed: zoomedPage != nil, didTurn: { turn(to: paging.group(for: $0)) }) { page in
                    leaf(page, isCurrent: paging.group(for: page) == current)
                        .padding(.horizontal, paging.spreads ? MDHSpacing.space3 : 0)
                        .frame(maxWidth: paging.spreads ? ReadingMeasure.spread / 2 : .infinity)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background { MDHColor.paper.onTapGesture(perform: tap) }
                }
            } else {
                scrollingPages
            }
        }
        .onChange(of: reduceMotion || voiceOver) { zoomedPage = nil }
        .environment(\.layoutDirection, .rightToLeft)
    }

    private var scrollingPages: some View {
        GeometryReader { window in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(0..<paging.count, id: \.self) { group in
                        spread(group, isCurrent: group == selection)
                            .frame(width: window.size.width, height: window.size.height)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollDisabled(zoomedPage != nil)
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $selection)
            .onAppear { selection = paging.group(for: edition.page(at: position)) }
            .onChange(of: selection) {
                guard let selection, (0..<paging.count).contains(selection),
                      paging.group(for: edition.page(at: position)) != selection else { return }
                turn(to: selection)
            }
            .onChange(of: position) {
                let group = paging.group(for: edition.page(at: position))
                if group != selection { selection = group }
            }
        }
    }

    private func turn(to group: Int) {
        zoomedPage = nil
        position = edition.pages[paging.pages(in: group).lowerBound]
    }

    private func spread(_ group: Int, isCurrent: Bool) -> some View {
        HStack(spacing: MDHSpacing.space2) {
            ForEach(paging.pages(in: group), id: \.self) { page in
                leaf(page, isCurrent: isCurrent)
            }
        }
        .padding(.horizontal, paging.spreads ? MDHSpacing.space3 : 0)
        .frame(maxWidth: paging.spreads ? ReadingMeasure.spread : .infinity)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { MDHColor.paper.onTapGesture(perform: tap) }
    }

    @ViewBuilder private func leaf(_ page: Int, isCurrent: Bool) -> some View {
        let leaf = QuranTextPage(edition: edition, page: page, isCurrent: isCurrent,
                                      fullScreen: fullScreen, showsLeafEdge: showsLeafEdge, onTap: tap) { isZoomed in
            if isZoomed { zoomedPage = page }
            else if zoomedPage == page { zoomedPage = nil }
        }
        if voiceOver {
            leaf.accessibilityRepresentation {
                VStack {
                    Text("Page \(page + 1)").accessibilityAddTraits(.isHeader)
                    ForEach(edition.ayahs(on: page), id: \.self) { index in
                        let ayah = edition.ayahs[index]
                        if ayah.number == 1 {
                            SourceText(edition.chapters[ayah.chapter - 1].arabic, language: .ar)
                                .accessibilityAddTraits(.isHeader)
                        }
                        if let bismillah = ayah.bismillah { SourceText(bismillah, language: .ar) }
                        SourceText(ayah.text, language: .ar)
                            .accessibilityAction(named: Text("Copy")) { UIPasteboard.general.string = ayah.text }
                    }
                }
                .accessibilityElement(children: .contain)
            }
        } else {
            leaf
        }
    }
}

private struct QuranContents: View {
    enum Section: String, CaseIterable { case surahs, juz, hizbs, pages, ayahs }
    let edition: QuranEdition
    let open: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var section: Section = .surahs
    @State private var hizbQuery = ""
    @State private var ayahQuery = ""
    @State private var ayahSearch: QuranAyahSearch?

    private var hizbMatches: [Int] {
        let digits = hizbQuery.compactMap(\.wholeNumberValue).map(String.init).joined()
        return edition.hizbs.indices.filter { digits.isEmpty || String($0 + 1).hasPrefix(digits) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Contents", selection: $section) {
                    Text("Surahs").tag(Section.surahs)
                    Text("Juz").tag(Section.juz)
                    Text("Hizbs").tag(Section.hizbs)
                    Text("Pages").tag(Section.pages)
                    Text("Ayahs").tag(Section.ayahs)
                }
                .pickerStyle(.segmented)
                .padding(MDHSpacing.space4)
                List {
                    switch section {
                    case .surahs:
                        ForEach(edition.chapters, id: \.number) { chapter in
                            Button { open(chapter.start) } label: {
                                HStack {
                                    Text(verbatim: chapter.transliteration)
                                    Spacer()
                                    SourceText(chapter.arabic, language: .ar)
                                }
                            }
                        }
                    case .juz:
                        ForEach(edition.juzs.indices, id: \.self) { index in
                            Button("Juz \(index + 1)") { open(edition.juzs[index]) }
                        }
                    case .hizbs:
                        TextField("Hizb number", text: $hizbQuery)
                            .keyboardType(.numberPad)
                        if hizbMatches.isEmpty { Text("No matching hizbs") }
                        ForEach(hizbMatches, id: \.self) { index in
                            Button("Hizb \(index + 1)") { open(edition.hizbs[index]) }
                        }
                    case .pages:
                        ForEach(edition.pages.indices, id: \.self) { index in
                            Button("Page \(index + 1)") { open(edition.pages[index]) }
                        }
                    case .ayahs:
                        TextField("Arabic text or ayah reference", text: $ayahQuery)
                            .autocorrectionDisabled()
                        let matches = ayahSearch?.matches(ayahQuery) ?? []
                        if ayahSearch != nil, !ayahQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, matches.isEmpty {
                            Text("No matching ayahs")
                        }
                        ForEach(matches, id: \.self) { index in
                            let ayah = edition.ayahs[index]
                            Button { open(index) } label: {
                                VStack(alignment: .leading, spacing: MDHSpacing.space2) {
                                    SourceText(ayah.text, language: .ar)
                                    Text(verbatim: "\(ayah.chapter):\(ayah.number)").mdhText(.caption)
                                }
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollDismissesKeyboard(.interactively)
                .id(section)
            }
            .task(id: section) {
                guard section == .ayahs, ayahSearch == nil else { return }
                let edition = edition
                ayahSearch = await Task.detached(priority: .userInitiated) { QuranAyahSearch(edition: edition) }.value
            }
            .background(MDHColor.paper)
            .navigationTitle("Contents")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

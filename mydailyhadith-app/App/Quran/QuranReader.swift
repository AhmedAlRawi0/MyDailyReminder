import HadithCore
import SwiftUI
import UIKit

struct QuranReader: View {
    @AppStorage("quran.ayah") private var position = 0
    @AppStorage("quran.mushaf") private var printed = false
    @AppStorage("quran.textScale") private var scale = 1.0
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var controls = true
    @State private var zoomed = false
    @State private var sheet: QuranSheet?

    var body: some View {
        GeometryReader { geometry in
            if let edition = QuranAssets.edition {
                let wide = geometry.size.width >= 2 * ReadingMeasure.minimumPassage + MDHSpacing.space3
                let paging = QuranPaging(pageCount: edition.pages.count,
                                         spreads: wide && !textSize.isAccessibilitySize && !voiceOver && !zoomed)
                let page = edition.page(at: position)
                VStack(spacing: 0) {
                    if controls || voiceOver { header(page: page, total: edition.pages.count) }

                    QuranPager(edition: edition, paging: paging, printed: printed && !voiceOver,
                               zoomed: zoomed && printed && !voiceOver, scale: scale, position: $position)
                        .id(paging.spreads)
                        .simultaneousGesture(TapGesture().onEnded {
                            if !voiceOver { controls.toggle() }
                        })
                        .accessibilityAction(named: Text("Show reading controls")) { controls = true }

                    if controls || voiceOver { pageControls(edition: edition, paging: paging, page: page) }
                }
                .sheet(item: $sheet) {
                    switch $0 {
                    case .contents:
                        QuranContents(edition: edition) { position = $0; sheet = nil }
                    case .options:
                        options
                    }
                }
                .onChange(of: printed) { zoomed = false }
                .onAppear {
                    if !edition.ayahs.indices.contains(position) { position = 0 }
                }
            } else {
                ContentUnavailableView("The Qur’an could not be loaded", systemImage: "book.closed")
            }
        }
        .background(MDHColor.paper)
        .toolbar(controls || voiceOver ? .visible : .hidden, for: .tabBar)
        .onDisappear { controls = true }
    }

    private func header(page: Int, total: Int) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack { pageTitle(page, total); Spacer(); actions }
            VStack(alignment: .leading, spacing: MDHSpacing.space1) { pageTitle(page, total); actions }
        }
        .padding(.horizontal, MDHSpacing.space4)
        .padding(.vertical, MDHSpacing.space1)
        .background(MDHColor.surface)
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
            action("Reading options", icon: "textformat.size") { sheet = .options }
        }
    }

    private func action(_ title: LocalizedStringKey, icon: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Label(title, systemImage: icon)
                .labelStyle(.iconOnly)
                .frame(minWidth: MDHSize.targetMin, minHeight: MDHSize.targetMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(MDHColor.lapis)
    }

    private func pageControls(edition: QuranEdition, paging: QuranPaging, page: Int) -> some View {
        let group = paging.group(for: page)
        return HStack {
            action("Previous", icon: "chevron.backward") {
                position = edition.pages[paging.pages(in: group - 1).lowerBound]
            }
            .disabled(group == 0)
            Spacer()
            if printed && !voiceOver {
                action(zoomed ? "Zoom out" : "Zoom in", icon: zoomed ? "minus.magnifyingglass" : "plus.magnifyingglass") {
                    zoomed.toggle()
                }
            }
            Spacer()
            action("Next", icon: "chevron.forward") {
                position = edition.pages[paging.pages(in: group + 1).lowerBound]
            }
            .disabled(group == paging.count - 1)
        }
        .environment(\.layoutDirection, .rightToLeft)
        .padding(.horizontal, MDHSpacing.space4)
        .background(MDHColor.surface)
    }

    private var options: some View {
        NavigationStack {
            Form {
                Picker("Reading options", selection: $printed) {
                    Text("Reading view").tag(false)
                    Text("Printed Madani").tag(true)
                }
                .pickerStyle(.inline)
                if !printed || voiceOver {
                    Stepper(value: $scale, in: 0.8...2, step: 0.1) {
                        Text("Text size \(scale, format: .percent.precision(.fractionLength(0)))")
                    }
                }
                Section {
                    Link("Uthmani text from Tanzil", destination: URL(string: "https://tanzil.net/docs/uthmani")!)
                    Link("Madani pages from the King Fahd Complex",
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
    let printed: Bool
    let zoomed: Bool
    let scale: Double
    @Binding var position: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selection: Int?

    var body: some View {
        let animates = !reduceMotion
        GeometryReader { window in
            if zoomed {
                let page = edition.page(at: position)
                ScrollView([.horizontal, .vertical]) {
                    PrintedQuranPage(page: page)
                        .frame(width: window.size.width * 1.65, height: window.size.height * 1.65)
                }
                .id(page)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 0) {
                        ForEach(0..<paging.count, id: \.self) { group in
                            spread(group)
                                .frame(width: window.size.width, height: window.size.height)
                                .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                    content.rotation3DEffect(.degrees(animates ? 10 * phase.value : 0),
                                                             axis: (x: 0, y: 1, z: 0),
                                                             anchor: phase.value < 0 ? .leading : .trailing)
                                        .opacity(animates ? 1 - abs(phase.value) * 0.12 : 1)
                                }
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $selection)
                .onAppear { selection = paging.group(for: edition.page(at: position)) }
                .onChange(of: selection) {
                    guard let selection, (0..<paging.count).contains(selection),
                          paging.group(for: edition.page(at: position)) != selection else { return }
                    position = edition.pages[paging.pages(in: selection).lowerBound]
                }
                .onChange(of: position) {
                    let group = paging.group(for: edition.page(at: position))
                    if group != selection { selection = group }
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func spread(_ group: Int) -> some View {
        HStack(spacing: MDHSpacing.space2) {
            ForEach(paging.pages(in: group), id: \.self) { page in
                if printed {
                    PrintedQuranPage(page: page)
                } else {
                    QuranTextPage(edition: edition, page: page, scale: scale, position: $position,
                                  isCurrent: group == selection)
                }
            }
        }
        .padding(.horizontal, MDHSpacing.space3)
        .frame(maxWidth: paging.spreads ? ReadingMeasure.spread : ReadingMeasure.single)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(MDHColor.paper)
    }
}

private struct QuranTextPage: View {
    let edition: QuranEdition
    let page: Int
    let scale: Double
    @Binding var position: Int
    let isCurrent: Bool
    @State private var visibleAyah: Int?
    @State private var userScrolled = false

    var body: some View {
        let range = edition.ayahs(on: page)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: MDHSpacing.space3) {
                ForEach(range, id: \.self) { index in
                    let ayah = edition.ayahs[index]
                    VStack(alignment: .leading, spacing: MDHSpacing.space1) {
                        if ayah.number == 1 {
                            ArabicText(edition.chapters[ayah.chapter - 1].arabic, style: .title)
                                .accessibilityAddTraits(.isHeader)
                        }
                        if let bismillah = ayah.bismillah {
                            ArabicText(bismillah, style: .hadithAr, scale: scale)
                        }
                        HStack(alignment: .bottom, spacing: MDHSpacing.space2) {
                            ArabicText(ayah.text, style: .hadithAr, scale: scale)
                            Text(ayah.number, format: .number).mdhText(.caption).foregroundStyle(MDHColor.inkMuted)
                        }
                    }
                    .id(index)
                }
            }
            .scrollTargetLayout()
            .padding(.vertical, MDHSpacing.space4)
        }
        .scrollPosition(id: $visibleAyah, anchor: .top)
        .onAppear { if range.contains(position) { visibleAyah = position } }
        .onChange(of: isCurrent) { userScrolled = false }
        .onChange(of: position) {
            guard position != visibleAyah else { return }
            userScrolled = false
            if range.contains(position) { visibleAyah = position }
        }
        .onChange(of: visibleAyah) {
            if userScrolled, isCurrent, let visibleAyah { position = visibleAyah }
        }
        .simultaneousGesture(DragGesture(minimumDistance: MDHSpacing.space2).onChanged { drag in
            if abs(drag.translation.height) > abs(drag.translation.width) { userScrolled = true }
        })
    }
}

private struct PrintedQuranPage: View {
    let page: Int
    @State private var image: UIImage?
    @State private var loading = true

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .accessibilityLabel(Text("Page \(page + 1)"))
            } else if loading {
                ProgressView()
            } else {
                ContentUnavailableView("The printed page could not be loaded", systemImage: "book.closed")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: page) {
            image = QuranAssets.pageImage(page).flatMap { UIImage(data: $0) }
            loading = false
        }
    }
}

private struct QuranContents: View {
    enum Section: String, CaseIterable { case surahs, juz, pages }
    let edition: QuranEdition
    let open: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var section: Section = .surahs

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Contents", selection: $section) {
                    Text("Surahs").tag(Section.surahs)
                    Text("Juz").tag(Section.juz)
                    Text("Pages").tag(Section.pages)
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
                    case .pages:
                        ForEach(edition.pages.indices, id: \.self) { index in
                            Button("Page \(index + 1)") { open(edition.pages[index]) }
                        }
                    }
                }
                .listStyle(.plain)
                .id(section)
            }
            .background(MDHColor.paper)
            .navigationTitle("Contents")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

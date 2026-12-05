import HadithCore
import SwiftUI
import UIKit

struct QuranReader: View {
    let fullScreen: Bool
    let toggleFullScreen: () -> Void
    @AppStorage("quran.ayah") private var position = 0
    @AppStorage("quran.mushaf") private var printed = true
    @AppStorage("quran.textScale") private var scale = 1.0
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var controls: Bool
    @State private var sheet: QuranSheet?

    init(fullScreen: Bool, toggleFullScreen: @escaping () -> Void) {
        self.fullScreen = fullScreen
        self.toggleFullScreen = toggleFullScreen
        _controls = State(initialValue: !fullScreen)
    }

    var body: some View {
        GeometryReader { geometry in
            let portrait = geometry.size.height >= geometry.size.width
            let wide = geometry.size.width >= 2 * ReadingMeasure.minimumPassage + MDHSpacing.space3
            let edition = QuranAssets.edition
            Group {
                if let edition {
                    let paging = QuranPaging(pageCount: edition.pages.count,
                                             spreads: wide && !portrait && !textSize.isAccessibilitySize && !voiceOver)
                    reader(edition: edition, paging: paging)
                } else {
                    ContentUnavailableView("The Qur’an could not be loaded", systemImage: "book.closed")
                }
            }
            .overlay(alignment: .topTrailing) {
                let coversPortraitPage = edition != nil && printed && portrait && wide
                if fullScreen && !controls && !voiceOver && !coversPortraitPage {
                    fullScreenButton(showsTitle: false)
                        .background(MDHColor.paper, in: RoundedRectangle(cornerRadius: MDHRadius.radiusSm))
                        .padding(MDHSpacing.space3)
                }
            }
        }
        .background { MDHColor.paper.ignoresSafeArea() }
        .toolbar(!fullScreen && (controls || voiceOver) ? .visible : .hidden, for: .tabBar)
        .onDisappear { controls = true }
    }

    private func reader(edition: QuranEdition, paging: QuranPaging) -> some View {
        let page = edition.page(at: position)
        let group = paging.group(for: page)
        return VStack(spacing: 0) {
            if controls || voiceOver { header(page: page, total: edition.pages.count) }

            QuranPager(edition: edition, paging: paging, printed: printed && !voiceOver,
                       scale: scale, position: $position) {
                if !voiceOver { controls.toggle() }
            }
                .id(paging.spreads)
                .accessibilityAction(named: Text("Show reading controls")) { controls = true }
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
            action("Reading options", icon: "textformat.size") { sheet = .options }
            fullScreenButton(showsTitle: true)
        }
    }

    private func fullScreenButton(showsTitle: Bool) -> some View {
        action(fullScreen ? "Exit full screen" : "Full screen",
               icon: fullScreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
               showsTitle: showsTitle, perform: toggleFullScreen)
    }

    private func action(_ title: LocalizedStringKey, icon: String, showsTitle: Bool = false,
                        perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            HStack(spacing: MDHSpacing.space1) {
                Image(systemName: icon)
                if showsTitle { Text(title).mdhText(.label) }
            }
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
    let scale: Double
    @Binding var position: Int
    let tap: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selection: Int?
    @State private var zoomedPage: Int?

    var body: some View {
        Group {
            if printed && !reduceMotion {
                let current = paging.group(for: edition.page(at: position))
                let first = paging.pages(in: current).lowerBound
                QuranBookCurl(selected: first, count: edition.pages.count, facing: paging.spreads,
                              zoomed: zoomedPage != nil, didTurn: { turn(to: paging.group(for: $0)) }) { page in
                    printedLeaf(page, isCurrent: paging.group(for: page) == current)
                        .padding(.horizontal, paging.spreads ? MDHSpacing.space3 : 0)
                        .frame(maxWidth: paging.spreads ? ReadingMeasure.spread / 2 : .infinity)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(MDHColor.paper)
                        .contentShape(Rectangle())
                        .simultaneousGesture(TapGesture().onEnded(tap))
                }
            } else {
                scrollingPages
            }
        }
        .onChange(of: printed) { zoomedPage = nil }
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
        let singlePrintedPage = printed && !paging.spreads
        let width = paging.spreads ? ReadingMeasure.spread : ReadingMeasure.single
        return HStack(spacing: MDHSpacing.space2) {
            ForEach(paging.pages(in: group), id: \.self) { page in
                if printed {
                    printedLeaf(page, isCurrent: isCurrent)
                } else {
                    QuranTextPage(edition: edition, page: page, scale: scale, position: $position,
                                  isCurrent: isCurrent)
                }
            }
        }
        .padding(.horizontal, singlePrintedPage ? 0 : MDHSpacing.space3)
        .frame(maxWidth: singlePrintedPage ? .infinity : width)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(MDHColor.paper)
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded(tap))
    }

    private func printedLeaf(_ page: Int, isCurrent: Bool) -> some View {
        PrintedQuranPage(page: page, isCurrent: isCurrent) { isZoomed in
            if isZoomed { zoomedPage = page }
            else if zoomedPage == page { zoomedPage = nil }
        }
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
    let isCurrent: Bool
    let onZoomChanged: (Bool) -> Void

    private static let images: NSCache<NSNumber, UIImage> = {
        let cache = NSCache<NSNumber, UIImage>()
        cache.countLimit = 6
        return cache
    }()

    private var image: UIImage? {
        let key = NSNumber(value: page)
        if let cached = Self.images.object(forKey: key) { return cached }
        guard let data = QuranAssets.pageImage(page), let image = UIImage(data: data) else { return nil }
        Self.images.setObject(image, forKey: key)
        return image
    }

    var body: some View {
        Group {
            if let image {
                QuranPrintedImage(image: image, page: page, isCurrent: isCurrent, onZoomChanged: onZoomChanged)
            } else {
                ContentUnavailableView("The printed page could not be loaded", systemImage: "book.closed")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct QuranPrintedImage: View {
    let image: UIImage
    let page: Int
    let isCurrent: Bool
    let onZoomChanged: (Bool) -> Void
    @State private var scale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @GestureState private var pinch: MagnifyGesture.Value?
    @GestureState private var drag: CGSize = .zero

    var body: some View {
        GeometryReader { geometry in
            let viewport = geometry.size
            let fit = min(viewport.width / image.size.width, viewport.height / image.size.height)
            let fitted = CGSize(width: image.size.width * fit, height: image.size.height * fit)
            let zoom = zoomLevel(for: pinch)
            let pan = panned(to: zoom, anchor: pinch?.startAnchor, in: viewport)
            let visible = bounded(CGSize(width: pan.width + drag.width, height: pan.height + drag.height),
                                  zoom: zoom, fitted: fitted, viewport: viewport)
            Image(uiImage: image)
                .resizable()
                .frame(width: fitted.width, height: fitted.height)
                .scaleEffect(zoom)
                .offset(visible)
                .frame(width: viewport.width, height: viewport.height)
                .contentShape(Rectangle())
                .clipped()
                .accessibilityLabel(Text("Page \(page + 1)"))
                .accessibilityValue(Text(Double(zoom), format: .percent.precision(.fractionLength(0))))
                .simultaneousGesture(MagnifyGesture()
                    .updating($pinch) { value, state, _ in state = value }
                    .onEnded { value in
                        let zoom = zoomLevel(for: value)
                        let next = zoom < 1.2 ? 1 : zoom
                        offset = bounded(panned(to: next, anchor: value.startAnchor, in: viewport),
                                         zoom: next, fitted: fitted, viewport: viewport)
                        scale = next
                        onZoomChanged(isCurrent && next > 1)
                    })
                .simultaneousGesture(DragGesture(minimumDistance: MDHSpacing.space2)
                    .updating($drag) { value, state, _ in
                        if scale > 1 && pinch == nil { state = value.translation }
                    }
                    .onEnded { value in
                        if scale > 1 && pinch == nil {
                            offset = bounded(CGSize(width: offset.width + value.translation.width,
                                                    height: offset.height + value.translation.height),
                                             zoom: scale, fitted: fitted, viewport: viewport)
                        }
                    }, including: scale > 1 ? .all : .none)
                .highPriorityGesture(TapGesture(count: 2).onEnded { resetZoom() },
                                     including: scale > 1 ? .all : .none)
        }
        .onChange(of: isCurrent) {
            if !isCurrent { resetZoom() }
        }
        .onDisappear { onZoomChanged(false) }
    }

    private func resetZoom() {
        scale = 1
        offset = .zero
        onZoomChanged(false)
    }

    private func zoomLevel(for gesture: MagnifyGesture.Value?) -> CGFloat {
        min(4, max(1, scale * (gesture?.magnification ?? 1)))
    }

    private func panned(to zoom: CGFloat, anchor: UnitPoint?, in viewport: CGSize) -> CGSize {
        guard let anchor else { return offset }
        let ratio = zoom / scale
        return CGSize(width: offset.width * ratio + (anchor.x - 0.5) * viewport.width * (1 - ratio),
                      height: offset.height * ratio + (anchor.y - 0.5) * viewport.height * (1 - ratio))
    }

    private func bounded(_ value: CGSize, zoom: CGFloat, fitted: CGSize, viewport: CGSize) -> CGSize {
        let x = max(0, (fitted.width * zoom - viewport.width) / 2)
        let y = max(0, (fitted.height * zoom - viewport.height) / 2)
        return CGSize(width: min(x, max(-x, value.width)), height: min(y, max(-y, value.height)))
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

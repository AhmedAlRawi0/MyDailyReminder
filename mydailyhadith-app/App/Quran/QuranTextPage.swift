import HadithCore
import SwiftUI
import UIKit

struct QuranTextPage: View {
    let edition: QuranEdition
    let page: Int
    let isCurrent: Bool
    let fullScreen: Bool
    let showsLeafEdge: Bool
    let onTap: () -> Void
    let onZoomChanged: (Bool) -> Void

    @State private var copiedAyah: Int?
    @State private var copyMenu = false
    @State private var scale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @GestureState private var pinch: MagnifyGesture.Value?
    @GestureState private var drag: CGSize = .zero

    var body: some View {
        GeometryReader { geometry in
            let viewport = geometry.size
            let width = max(1, viewport.width - 2 * MDHSpacing.space2)
            let fit = min(width / QuranVectorPage.width, max(1, viewport.height - 2 * MDHSize.targetMin) / QuranVectorPage.height)
            let measure = QuranVectorPage.width * fit
            let fitted = CGSize(width: measure, height: QuranVectorPage.height * fit)
            let artwork = try? QuranAssets.vectors?.page(page)
            let zoom = zoomLevel(for: pinch)
            let pan = panned(to: zoom, anchor: pinch?.startAnchor, in: viewport)
            let visible = bounded(CGSize(width: pan.width + drag.width, height: pan.height + drag.height),
                                  zoom: zoom, fitted: fitted, viewport: viewport)
            ZStack {
                if zoom == 1 {
                    let band = fullScreen
                        ? MDHSize.targetMin / 2
                        : max(MDHSize.targetMin / 2, (viewport.height - fitted.height) / 2 - MDHSize.targetMin / 2)
                    runningHeadings
                        .frame(width: measure)
                        .position(x: viewport.width / 2, y: band)
                    Text(QuranEdition.arabicNumber(page + 1))
                        .font(.custom("Amiri-Regular", fixedSize: 19))
                        .foregroundStyle(MDHColor.inkMuted)
                        .position(x: viewport.width / 2, y: viewport.height - band)
                        .accessibilityHidden(true)
                }

                if let artwork {
                    let factor = fit * zoom
                    let origin = CGPoint(x: (viewport.width - fitted.width * zoom) / 2 + visible.width,
                                         y: (viewport.height - fitted.height * zoom) / 2 + visible.height)
                    Canvas { context, _ in
                        var ink = context
                        ink.translateBy(x: origin.x, y: origin.y)
                        ink.scaleBy(x: factor, y: factor)
                        for path in artwork.paths {
                            ink.fill(path, with: .color(MDHColor.ink), style: FillStyle(eoFill: true))
                        }
                    }
                    .accessibilityHidden(true)
                    .gesture(LongPressGesture().sequenced(before: DragGesture(minimumDistance: 0))
                        .onEnded { state in
                            guard isCurrent, case let .second(true, touch?) = state else { return }
                            let point = CGPoint(x: (touch.startLocation.x - origin.x) / factor,
                                                y: (touch.startLocation.y - origin.y) / factor)
                            if let index = artwork.ayah(at: point), edition.ayahs.indices.contains(index) {
                                copiedAyah = index
                                copyMenu = true
                            }
                        })
                } else {
                    ContentUnavailableView("The Qur’an could not be loaded", systemImage: "book.closed")
                }
            }
                .frame(width: viewport.width, height: viewport.height)
                .contentShape(Rectangle())
                .clipped()
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text("Page \(page + 1)"))
                .accessibilityIdentifier("quran-page-\(page + 1)")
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
                .simultaneousGesture(tapGesture)
        }
        .overlay(alignment: page.isMultiple(of: 2) ? .trailing : .leading) {
            if showsLeafEdge {
                Capsule().fill(MDHColor.hairline)
                    .frame(width: MDHSpacing.space1 / 2, height: MDHSize.targetMin)
                    .overlay {
                        Capsule().fill(MDHColor.lapis.opacity(0.7))
                            .frame(height: MDHSpacing.space3)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        // Text offsets follow physical screen coordinates inside the right-to-left book.
        .environment(\.layoutDirection, .leftToRight)
        .onChange(of: isCurrent) {
            if !isCurrent { resetZoom() }
        }
        .onDisappear { onZoomChanged(false) }
        .confirmationDialog("Copy", isPresented: $copyMenu, presenting: copiedAyah) { index in
            Button("Copy") { UIPasteboard.general.string = edition.ayahs[index].text }
        } message: { index in
            Text(verbatim: edition.ayahs[index].text)
        }
    }

    private var runningHeadings: some View {
        let start = edition.pages[page]
        let chapter = edition.chapters[edition.ayahs[start].chapter - 1]
        let juz = (edition.juzs.lastIndex { $0 <= start } ?? 0) + 1
        return HStack {
            Text("Juz \(juz)")
                .mdhText(.caption)
            Spacer()
            Text(chapter.arabic)
                .font(.custom("Amiri-Regular", fixedSize: 19))
        }
        .lineLimit(1)
        .foregroundStyle(MDHColor.inkMuted)
    }

    private var tapGesture: AnyGesture<Void> {
        if scale == 1 { return AnyGesture(TapGesture().onEnded(onTap)) }
        return AnyGesture(TapGesture(count: 2).exclusively(before: TapGesture())
            .onEnded { result in
                switch result {
                case .first: resetZoom()
                case .second: onTap()
                }
            }
            .map { _ in () })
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

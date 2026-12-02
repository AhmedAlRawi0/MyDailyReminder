import HadithCore
import SwiftUI

/// Secondary button (DESIGN.md 7): surface capsule with an edge border.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .mdhText(.headline)
            .foregroundStyle(MDHColor.ink)
            .padding(.horizontal, MDHSpacing.space5)
            .frame(maxWidth: .infinity, minHeight: MDHSize.buttonHeight)
            .background(MDHColor.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(MDHColor.edge))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Capsule())
    }
}

/// Quiet button: lapis text, no fill. For links such as Open on HadeethEnc.
struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .mdhText(.headline)
            .foregroundStyle(MDHColor.lapis)
            .padding(.horizontal, MDHSpacing.space3)
            .frame(minHeight: MDHSize.targetMin)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(Rectangle())
    }
}

/// Previous and Next side by side; stacked at accessibility text sizes.
struct StepButtons: View {
    let previous: () -> Void
    let next: () -> Void
    let nextLabel: LocalizedStringKey

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: MDHSpacing.space3) { buttons }
            VStack(spacing: MDHSpacing.space3) { buttons }
        }
    }

    @ViewBuilder private var buttons: some View {
        Button(action: previous) { Text("Previous") }.buttonStyle(SecondaryButtonStyle())
        Button(action: next) { Text(nextLabel) }.buttonStyle(SecondaryButtonStyle())
    }
}

/// A heading above a reader section.
struct SectionHeading: View {
    let title: LocalizedStringKey
    init(_ title: LocalizedStringKey) { self.title = title }

    var body: some View {
        Text(title)
            .mdhText(.title)
            .foregroundStyle(MDHColor.ink)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A HadeethEnc topic name, styled as an idle chip. Tappable from milestone 4.
struct TopicTag: View {
    let text: String
    let language: ContentLanguage

    var body: some View {
        SourceText(text, language: language)
            .mdhText(.label, latinTracking: false)
            .foregroundStyle(MDHColor.ink)
            .padding(.horizontal, MDHSpacing.space3)
            .frame(minHeight: 36)
            .background(MDHColor.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(MDHColor.edge))
    }
}

/// Lays children out in rows, wrapping onto new lines. Follows the layout direction.
struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for (index, size) in row.items {
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                                      proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var items: [(Int, CGSize)] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for (i, subview) in subviews.enumerated() {
            var size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
            size.width = min(size.width, width)
            if !rows[rows.count - 1].items.isEmpty, rows[rows.count - 1].width + spacing + size.width > width {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width += (row.items.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.items.append((i, size))
            rows[rows.count - 1] = row
        }
        return rows.filter { !$0.items.isEmpty }
    }
}

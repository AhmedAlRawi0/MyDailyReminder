import SwiftUI

/// Reading measures and window breakpoints, independent of the device model.
enum ReadingMeasure {
    static let single: CGFloat = 640
    static let spread: CGFloat = 1080
    static let minimumPassage: CGFloat = 324
    static let librarySplit: CGFloat = 920
}

/// Preserve the Arabic-first reading order and give each language its own line length.
/// A compact window or accessibility text size always uses a single column.
struct ReadingColumns: Layout {
    var allowsSpread = true
    var spacing = MDHSpacing.space5

    private func isSpread(_ width: CGFloat, count: Int) -> Bool {
        allowsSpread && count == 2 && width >= 2 * ReadingMeasure.minimumPassage + spacing
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? ReadingMeasure.single
        let spread = isSpread(width, count: subviews.count)
        let columnWidth = spread ? (width - spacing) / 2 : min(width, ReadingMeasure.single)
        let heights = subviews.map { $0.sizeThatFits(.init(width: columnWidth, height: nil)).height }
        let height = spread ? heights.max() ?? 0 : heights.reduce(0, +) + spacing * CGFloat(max(0, heights.count - 1))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let spread = isSpread(bounds.width, count: subviews.count)
        let columnWidth = spread ? (bounds.width - spacing) / 2 : min(bounds.width, ReadingMeasure.single)
        let column = ProposedViewSize(width: columnWidth, height: nil)
        var y = bounds.minY
        for (offset, view) in subviews.enumerated() {
            let x = spread ? bounds.minX + CGFloat(offset) * (columnWidth + spacing) : bounds.midX - columnWidth / 2
            view.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: column)
            if !spread { y += view.sizeThatFits(column).height + spacing }
        }
    }
}

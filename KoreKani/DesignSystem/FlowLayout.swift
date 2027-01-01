import SwiftUI

/// Puts its views side by side and starts a new row when one no longer fits, like words in a text.
/// A view wider than a whole row gets the row's width.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    var rowSpacing: CGFloat = 4
    var alignment: HorizontalAlignment = .leading

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let rows = rows(for: subviews, width: proposal.width ?? .infinity)
        let height = rows.map(\.height).reduce(0, +) + rowSpacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        var y = bounds.minY
        for row in rows(for: subviews, width: bounds.width) {
            var x = alignment == .center ? bounds.midX - row.width / 2 : bounds.minX
            for index in row.indices {
                let (size, proposal) = measure(subviews[index], width: bounds.width)
                subviews[index].place(at: CGPoint(x: x, y: y + row.height / 2), anchor: .leading, proposal: proposal)
                x += size.width + spacing
            }
            y += row.height + rowSpacing
        }
    }

    /// The proposal must be the measured one: given its exact ideal size, a stack still shares the width
    /// out evenly and cuts off its longest text.
    private func measure(_ view: LayoutSubview, width: CGFloat) -> (CGSize, ProposedViewSize) {
        let ideal = view.sizeThatFits(.unspecified)
        if ideal.width <= width { return (ideal, .unspecified) }
        let proposal = ProposedViewSize(width: width, height: nil)
        return (view.sizeThatFits(proposal), proposal)
    }

    private func rows(for subviews: Subviews, width: CGFloat) -> [Row] {
        var rows = [Row()]
        for index in subviews.indices {
            let (size, _) = measure(subviews[index], width: width)
            if let last = rows.last, !last.indices.isEmpty, last.width + spacing + size.width > width { rows.append(Row()) }
            let end = rows.count - 1
            rows[end].width += size.width + (rows[end].indices.isEmpty ? 0 : spacing)
            rows[end].height = max(rows[end].height, size.height)
            rows[end].indices.append(index)
        }
        return rows
    }
}

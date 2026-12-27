import SwiftUI

extension AppTheme {
    /// Icon colour of a level status.
    func browseStatusColor(_ status: BrowseLevelStatus) -> Color {
        switch status {
        case .locked: secondaryText
        case .inProgress: tint
        case .done: stageColor(.plant)
        case .harvested: stageColor(.harvested)
        }
    }
}

/// One square of the grid: number, status icon, progress; a strong tint border and a marker for
/// the current level. Card language of the design, scaled down to tile size.
struct BrowseLevelTileView: View {
    let tile: BrowseLevelTile
    @Environment(\.theme) private var theme

    var body: some View {
        let style = theme.cardStyle
        let shape = RoundedRectangle(cornerRadius: min(style.cornerRadius, 14), style: .continuous)
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            // The marker covers the top edge of the current square: its content starts below it.
            .overlay { content.padding(6).padding(.top, tile.isCurrent ? 8 : 0) }
            .background {
                ZStack {
                    if tile.status != .locked {
                        switch style.shadow {
                        case .none: EmptyView()
                        case .glow:
                            if tile.isCurrent { shape.fill(theme.tint).blur(radius: 8).opacity(0.45) }
                        case .hardOffset(let offset):
                            shape.fill(theme.border).offset(x: offset * 0.75, y: offset * 0.75)
                        }
                    }
                    shape.fill(tile.status == .locked ? theme.track : theme.surface)
                    if tile.status == .done || tile.status == .harvested {
                        shape.fill(theme.browseStatusColor(tile.status).opacity(0.14))
                    }
                }
            }
            .overlay {
                if tile.isCurrent {
                    shape.strokeBorder(theme.tint, lineWidth: max(style.borderWidth + 1, 3))
                } else if style.borderWidth > 0 {
                    shape.strokeBorder(theme.border, lineWidth: style.borderWidth)
                }
            }
            .overlay(alignment: .top) {
                if tile.isCurrent { hereMarker }
            }
            .contentShape(shape)
    }

    private var content: some View {
        VStack(spacing: 2) {
            Text(tile.level, format: .number)
                .font(.headline.monospacedDigit())
                .foregroundStyle(tile.status == .locked ? theme.secondaryText : theme.text)
            Image(systemName: tile.status.symbolName)
                .font(.subheadline)
                .foregroundStyle(theme.browseStatusColor(tile.status))
            // Locked squares keep the space, so numbers and icons line up across a row.
            progressBar.opacity(tile.status == .locked ? 0 : 1)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
    }

    /// Known share, with the harvested share painted over it.
    private var progressBar: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(theme.track)
                Rectangle().fill(theme.stageColor(.plant))
                    .frame(width: proxy.size.width * tile.knownFraction)
                Rectangle().fill(theme.stageColor(.harvested))
                    .frame(width: proxy.size.width * tile.harvestedFraction)
            }
            .clipShape(Capsule())
        }
        .frame(height: 5)
        .padding(.horizontal, 4)
    }

    /// Sits on the top edge and may be wider than the square, so it is never truncated.
    private var hereMarker: some View {
        Text("browse.here", tableName: "Browse")
            .font(.caption2.bold())
            .foregroundStyle(theme.onAccent)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(theme.accent, in: Capsule())
            .fixedSize()
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .alignmentGuide(.top) { $0[VerticalAlignment.center] }
    }
}

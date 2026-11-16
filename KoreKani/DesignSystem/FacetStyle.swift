import SwiftUI
import KoreanCore

/// Label, color and icon of the two question facets (design §5, R5.4). Meaning is indigo,
/// Recall is orange; the label and icon always accompany the color (R11.5).
extension Facet {
    /// "Bedeutung?" / "Auf Koreanisch?".
    var label: LocalizedStringResource {
        switch self {
        case .meaning: LocalizedStringResource("facet.meaning.label")
        case .recall: LocalizedStringResource("facet.recall.label")
        }
    }

    var color: Color {
        switch self {
        case .meaning: .indigo
        case .recall: .orange
        }
    }

    var symbolName: String {
        switch self {
        case .meaning: "character.book.closed"
        case .recall: "pencil.line"
        }
    }
}

/// The facet label as a capsule: icon + text on the facet color's tint.
struct FacetBadge: View {
    let facet: Facet

    var body: some View {
        Label {
            Text(facet.label).foregroundStyle(.primary)
        } icon: {
            // Orange text is hard to read on light backgrounds: the icon and the tint carry the
            // facet color, the label stays primary.
            Image(systemName: facet.symbolName).foregroundStyle(facet.color)
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(facet.color.opacity(0.15), in: Capsule())
    }
}

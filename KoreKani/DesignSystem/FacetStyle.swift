import SwiftUI
import KoreanCore

/// Label, color and icon of the two question facets (design §5, R5.4). The colour comes from the
/// theme; the label and icon always accompany it (R11.5).
extension Facet {
    /// "Bedeutung?" / "Auf Koreanisch?".
    var label: LocalizedStringResource {
        switch self {
        case .meaning: LocalizedStringResource("facet.meaning.label")
        case .recall: LocalizedStringResource("facet.recall.label")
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
    @Environment(\.theme) private var theme

    var body: some View {
        Label {
            Text(facet.label).foregroundStyle(theme.text)
        } icon: {
            // Orange text is hard to read on light backgrounds: the icon and the tint carry the
            // facet color, the label stays primary.
            Image(systemName: facet.symbolName).foregroundStyle(theme.facetColor(facet))
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(theme.facetColor(facet).opacity(0.15), in: Capsule())
    }
}

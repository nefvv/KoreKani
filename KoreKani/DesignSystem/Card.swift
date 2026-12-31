import SwiftUI

/// A container in the current design's card style (R22.2, design §8, §16): Garten soft fill,
/// Hanji and Taegeuk bordered, Seoul bei Nacht with a glow, Pop with a thick outline and a hard
/// shadow. Use for the Home cards, lesson card sections and feedback panels; use `Form`/`List`
/// for settings and lists.
struct Card<Content: View>: View {
    private let content: Content
    @Environment(\.theme) private var theme

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        let style = theme.cardStyle
        let shape = RoundedRectangle(cornerRadius: style.cornerRadius, style: .continuous)
        content
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    switch style.shadow {
                    case .none: EmptyView()
                    case .glow: shape.fill(theme.accent).blur(radius: 14).opacity(0.18)
                    case .hardOffset(let offset): shape.fill(theme.border).offset(x: offset, y: offset)
                    }
                    shape.fill(theme.surface)
                }
            }
            .overlay {
                if style.borderWidth > 0 { shape.strokeBorder(theme.border, lineWidth: style.borderWidth) }
            }
    }
}

extension View {
    /// A box in a see-through `tint` on the plain background colour, so the drawn picture of a pastel
    /// design (R22.7) never shows through behind text. ThemeContrastTests assumes exactly this base.
    func tintedBox(_ tint: Color, cornerRadius: CGFloat) -> some View {
        modifier(TintedBox(tint: tint, cornerRadius: cornerRadius))
    }
}

private struct TintedBox: ViewModifier {
    let tint: Color
    let cornerRadius: CGFloat
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(tint, in: shape)
            .background(theme.background, in: shape)
    }
}

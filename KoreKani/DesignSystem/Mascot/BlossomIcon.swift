import SwiftUI

/// One "Blüte" (R31.5) as a symbol: the cherry blossom Kani wears, in the colours of the design.
struct BlossomIcon: View {
    var size: CGFloat = 36
    @Environment(\.theme) private var theme

    var body: some View {
        let center = CGPoint(x: size / 2, y: size / 2)
        let flower = BlossomPath.flower(at: center, radius: size * 0.48)
        ZStack {
            flower.fill(theme.accent)
            flower.stroke(theme.tint, style: StrokeStyle(lineWidth: max(1, size / 24), lineJoin: .round))
            BlossomPath.dot(at: center, radius: size * 0.1).fill(theme.highlight)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview {
    HStack {
        ForEach(ThemeID.allCases) { id in BlossomIcon().environment(\.theme, id.theme) }
    }
}
#endif

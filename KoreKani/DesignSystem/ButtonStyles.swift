import SwiftUI

extension View {
    /// The one prominent action of a screen: large, full width, drawn in the current design's
    /// button look (R22.2). Put it at the bottom, in the thumb zone.
    func primaryButtonStyle() -> some View {
        buttonStyle(ThemedButtonStyle(isPrimary: true))
            .frame(maxWidth: .infinity)
    }

    /// A less prominent action next to a primary one (R2.2): surface fill with the design's
    /// border, large, full width.
    func secondaryButtonStyle() -> some View {
        buttonStyle(ThemedButtonStyle(isPrimary: false))
            .frame(maxWidth: .infinity)
    }
}

/// Primary and secondary buttons of the current design. The environment is read inside the
/// body view, because a `ButtonStyle` value itself has no environment.
struct ThemedButtonStyle: ButtonStyle {
    let isPrimary: Bool

    func makeBody(configuration: Configuration) -> some View {
        ThemedButtonBody(configuration: configuration, isPrimary: isPrimary)
    }
}

private struct ThemedButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let isPrimary: Bool
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled

    private var look: ButtonLook { theme.buttonLook }

    var body: some View {
        let fill = isPrimary ? theme.primaryFill : theme.surface
        let label = isPrimary ? theme.primaryLabel : theme.text
        let pressed = configuration.isPressed
        let outline = look.outlineWidth > 0 ? look.outlineWidth : (isPrimary ? 0 : 1)
        let lineColor = look.outlineWidth > 0 ? theme.border : (isPrimary ? Color.clear : theme.border)

        configuration.label
            .font(.headline)
            .foregroundStyle(label)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background { shapeView(fill) }
            .overlay { shapeStroke(lineColor, width: outline) }
            .background { shadowView }
            .offset(x: pressed ? hardOffset / 2 : 0, y: pressed ? hardOffset / 2 : 0)
            .opacity(isEnabled ? (pressed ? 0.85 : 1) : 0.4)
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.1), value: pressed)
    }

    private var hardOffset: CGFloat {
        if case .hardOffset(let value) = look.shadow { value } else { 0 }
    }

    @ViewBuilder private func shapeView(_ color: Color) -> some View {
        switch look.shape {
        case .capsule: Capsule().fill(color)
        case .rounded(let radius): RoundedRectangle(cornerRadius: radius, style: .continuous).fill(color)
        }
    }

    @ViewBuilder private func shapeStroke(_ color: Color, width: CGFloat) -> some View {
        if width > 0 {
            switch look.shape {
            case .capsule: Capsule().strokeBorder(color, lineWidth: width)
            case .rounded(let radius): RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(color, lineWidth: width)
            }
        }
    }

    @ViewBuilder private var shadowView: some View {
        switch look.shadow {
        case .none: EmptyView()
        case .glow:
            if isPrimary { shapeView(theme.accent).blur(radius: 10).opacity(0.45) }
        case .hardOffset(let offset):
            shapeView(theme.border).offset(x: offset, y: offset)
        }
    }
}

import SwiftUI

extension View {
    /// The one prominent action of a screen: `.borderedProminent`, large, full width, capsule
    /// (design §8). Put it at the bottom, in the thumb zone.
    func primaryButtonStyle() -> some View {
        buttonStyle(.borderedProminent)
            .controlSize(.large)
            .buttonBorderShape(.capsule)
            .frame(maxWidth: .infinity)
    }

    /// A less prominent action next to a primary one (R2.2): `.bordered`, large, full width.
    func secondaryButtonStyle() -> some View {
        buttonStyle(.bordered)
            .controlSize(.large)
            .buttonBorderShape(.capsule)
            .frame(maxWidth: .infinity)
    }
}

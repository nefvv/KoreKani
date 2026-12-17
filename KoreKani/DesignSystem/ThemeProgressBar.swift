import SwiftUI

/// A rounded progress bar: a light `track` (not the border colour, which is ink in Pop) and the
/// accent as fill. Hidden from VoiceOver; screens read their numbers as text.
struct ThemeProgressBar: View {
    let fraction: Double
    var height: CGFloat = 14
    @Environment(\.theme) private var theme

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(theme.track)
                Capsule().fill(theme.accent)
                    .frame(width: max(height, proxy.size.width * min(max(fraction, 0), 1)))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

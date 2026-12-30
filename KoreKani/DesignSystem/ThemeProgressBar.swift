import SwiftUI

/// A rounded progress bar: a light `track` (not the border colour, which is ink in Pop) and the
/// accent as fill. Hidden from VoiceOver; screens read their numbers as text.
///
/// With a `mascot` mood Kani stands on the bar at the end of the filled part. The space above the bar
/// is always the same, so a new mood or a hop never moves the content below; a hop may reach a
/// little above it. Without Kani (no mood, or "Maskottchen zeigen" off) it is only the bar.
struct ThemeProgressBar: View {
    let fraction: Double
    var height: CGFloat = 14
    /// With a mood, the mascot stands at the end of the filled part and walks along (R30.1).
    var mascot: MascotMood?
    @Environment(\.theme) private var theme
    @Environment(\.showsMascot) private var showsMascot
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let mascotSize: CGFloat = 32

    var body: some View {
        let kani = showsMascot ? mascot : nil
        GeometryReader { proxy in
            let filled = max(height, proxy.size.width * min(max(fraction, 0), 1))
            ZStack(alignment: .bottomLeading) {
                Capsule().fill(theme.track).frame(height: height)
                Capsule().fill(theme.accent).frame(width: filled, height: height)
                if let kani {
                    walkingKani(kani)
                        .offset(
                            x: Self.mascotX(filled: filled, width: proxy.size.width),
                            y: Self.mascotSize * KaniArtwork.footMargin - height + 1.5
                        )
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
            .animation(kani == nil || reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.2), value: fraction)
        }
        .frame(height: kani == nil ? height : height + Self.mascotSize * 0.76)
        .accessibilityHidden(true)
    }

    /// Left edge of Kani: centred on the end of the fill, but never beyond the ends of the bar.
    static func mascotX(filled: CGFloat, width: CGFloat) -> CGFloat {
        min(max(filled - mascotSize / 2, 0), max(width - mascotSize, 0))
    }

    private struct Step {
        var tilt = 0.0
        var lift = 0.0
    }

    /// Rocks from leg to leg while the bar moves; still with Reduce Motion. In speed mode a right answer
    /// moves the bar without ever showing `.happy`: then the hop happens here (R30.1).
    private func walkingKani(_ mood: MascotMood) -> some View {
        KeyframeAnimator(initialValue: Step(), trigger: reduceMotion ? 0 : fraction) { step in
            MascotView(mood: mood, size: Self.mascotSize)
                .rotationEffect(.degrees(step.tilt), anchor: UnitPoint(x: 0.5, y: 0.92))
                .offset(y: -step.lift)
        } keyframes: { _ in
            KeyframeTrack(\.tilt) {
                for step in [7.0, -7, 6, -5, 3] { LinearKeyframe(step, duration: 0.1) }
                LinearKeyframe(0, duration: 0.1)
            }
            KeyframeTrack(\.lift) {
                CubicKeyframe(mood == .idle ? Self.mascotSize * 0.25 : 0, duration: 0.16)
                CubicKeyframe(0, duration: 0.18)
            }
        }
    }
}

#if DEBUG
#Preview("Progress bar with Kani") {
    @Previewable @State var step = 0
    VStack(spacing: 32) {
        ForEach([0, 0.03, 0.5, 1], id: \.self) { ThemeProgressBar(fraction: $0, height: 8, mascot: .idle) }
        ThemeProgressBar(fraction: Double(step) / 8, height: 8, mascot: step.isMultiple(of: 3) ? .oops : .happy)
        ThemeProgressBar(fraction: 0.4)
        Button { step = (step + 1) % 9 } label: { Text("common.next") }.primaryButtonStyle()
    }
    .padding()
    .frame(maxHeight: .infinity)
    .themedScreen()
}
#endif

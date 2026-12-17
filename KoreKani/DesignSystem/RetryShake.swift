import SwiftUI

extension View {
    /// Shakes the view when `trigger` changes (R6.5, R6.6). With Reduce Motion it does not move
    /// but flashes a highlight instead (R11.5).
    func retryShake(trigger: Int) -> some View {
        modifier(RetryShake(trigger: trigger))
    }
}

private struct RetryShake: ViewModifier {
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.theme) private var theme

    private struct Frame {
        var offset: CGFloat = 0
        var highlight: Double = 0
    }

    func body(content: Content) -> some View {
        let reduceMotion = reduceMotion
        let flash = theme.warning
        return content.keyframeAnimator(initialValue: Frame(), trigger: trigger) { view, frame in
            view
                .offset(x: reduceMotion ? 0 : frame.offset)
                .background(flash.opacity(frame.highlight), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        } keyframes: { _ in
            KeyframeTrack(\.offset) {
                LinearKeyframe(0, duration: 0.01)
                LinearKeyframe(-10, duration: 0.06)
                LinearKeyframe(10, duration: 0.08)
                LinearKeyframe(-6, duration: 0.08)
                LinearKeyframe(6, duration: 0.08)
                LinearKeyframe(0, duration: 0.06)
            }
            KeyframeTrack(\.highlight) {
                LinearKeyframe(0.0, duration: 0.01)
                LinearKeyframe(0.3, duration: 0.1)
                LinearKeyframe(0.0, duration: 0.4)
            }
        }
    }
}

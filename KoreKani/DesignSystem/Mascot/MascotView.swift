import SwiftUI

/// What the mascot is doing (R30.2).
enum MascotMood: String, CaseIterable, Sendable {
    case idle, happy, oops, sleeping, celebrating, thinking
}

/// Kani, the flower crab (꽃게) with a cherry blossom (R30). Decorative: hidden from VoiceOver, and
/// nothing at all when "Maskottchen zeigen" is off.
struct MascotView: View {
    let mood: MascotMood
    var size: CGFloat = 96
    @Environment(\.showsMascot) private var showsMascot

    var body: some View {
        if showsMascot {
            Color.clear
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        }
    }
}

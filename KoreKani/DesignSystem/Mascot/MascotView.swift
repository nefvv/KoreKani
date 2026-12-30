import SwiftUI

/// What the mascot is doing (R30.2).
enum MascotMood: String, CaseIterable, Sendable {
    case idle, happy, oops, sleeping, celebrating, thinking
}

/// Kani, the flower crab (꽃게) with a cherry blossom (R30). Decorative: hidden from VoiceOver, and
/// nothing at all when "Maskottchen zeigen" is off.
///
/// A new mood makes Kani hop or blink once; nothing moves in between, and with Reduce Motion only
/// the pose changes (R30.3).
struct MascotView: View {
    let mood: MascotMood
    var size: CGFloat = 96
    @Environment(\.showsMascot) private var showsMascot
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var moves = 0

    var body: some View {
        if showsMascot {
            KeyframeAnimator(initialValue: KaniMove(), trigger: moves) { move in
                KaniCanvas(mood: mood, eyesOpen: move.eyes, size: size)
                    .scaleEffect(x: 2 - move.stretch, y: move.stretch, anchor: UnitPoint(x: 0.5, y: 0.92))
                    .rotationEffect(.degrees(move.tilt), anchor: UnitPoint(x: 0.5, y: 0.92))
                    .offset(y: -move.height * size)
            } keyframes: { _ in
                let hop = mood.hop
                KeyframeTrack(\.height) {
                    CubicKeyframe(0, duration: 0.08)
                    CubicKeyframe(hop, duration: 0.16)
                    CubicKeyframe(0, duration: 0.16)
                    CubicKeyframe(hop * 0.35, duration: 0.11)
                    CubicKeyframe(0, duration: 0.11)
                }
                KeyframeTrack(\.stretch) {
                    CubicKeyframe(hop > 0 ? 0.88 : 0.96, duration: 0.08)
                    CubicKeyframe(hop > 0 ? 1.08 : 1, duration: 0.14)
                    CubicKeyframe(hop > 0 ? 0.92 : 1, duration: 0.2)
                    SpringKeyframe(1, duration: 0.3)
                }
                KeyframeTrack(\.tilt) {
                    let shake = mood == .oops ? 7.0 : 0
                    LinearKeyframe(-shake, duration: 0.07)
                    LinearKeyframe(shake, duration: 0.1)
                    LinearKeyframe(-shake * 0.6, duration: 0.1)
                    LinearKeyframe(0, duration: 0.1)
                }
                KeyframeTrack(\.eyes) {
                    LinearKeyframe(1, duration: 0.45)
                    LinearKeyframe(0, duration: 0.07)
                    LinearKeyframe(1, duration: 0.1)
                }
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
            .onChange(of: mood) { move() }
            .onAppear { if mood == .happy || mood == .celebrating { move() } }
        }
    }

    private func move() {
        if !reduceMotion { moves += 1 }
    }
}

private extension MascotMood {
    /// Height of the hop when the mood begins, as a part of the size.
    var hop: Double {
        switch self {
        case .happy: 0.24
        case .celebrating: 0.2
        case .oops: 0.08
        case .idle, .sleeping, .thinking: 0
        }
    }
}

private struct KaniMove {
    var height = 0.0
    var stretch = 1.0
    var tilt = 0.0
    var eyes = 1.0
}

private struct KaniCanvas: View {
    let mood: MascotMood
    let eyesOpen: Double
    let size: CGFloat

    var body: some View {
        Canvas { context, canvas in
            let scale = canvas.width / 100
            context.scaleBy(x: scale, y: scale)
            // Never thinner than about a point: that keeps the crab readable on the progress bar.
            let line = min(max(1.9, 0.9 / scale), 3.4)
            KaniArtwork(mood: mood, eyesOpen: eyesOpen, line: line, showsDetails: size >= 44).draw(in: context)
        }
        .frame(width: size, height: size)
    }
}

#if DEBUG
#Preview("Kani, all moods") {
    @Previewable @State var mood = MascotMood.idle
    ScrollView {
        VStack(spacing: 20) {
            MascotView(mood: mood, size: 160)
            Picker(selection: $mood) {
                ForEach(MascotMood.allCases, id: \.self) { Text(verbatim: $0.rawValue).tag($0) }
            } label: { EmptyView() }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))]) {
                ForEach(MascotMood.allCases, id: \.self) { MascotView(mood: $0, size: 96) }
            }
            HStack { ForEach(MascotMood.allCases, id: \.self) { MascotView(mood: $0, size: 28) } }
        }
        .padding()
    }
    .themedScreen()
}
#endif

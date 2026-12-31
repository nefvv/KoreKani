import SwiftUI

/// The drawn picture behind a pastel design (R22.7): flat shapes at the top and bottom edge, calm in
/// the middle. Every shape is drawn opaque in one of its `inks`, so text on the picture never
/// stands on anything darker than those (light) or lighter (dark); ThemeContrastTests checks them.
enum Backdrop: Sendable, Equatable, CaseIterable {
    case bluete, seoul, jeju, busan, herbst, winter, boseong, gyeongju

    /// Every colour of the drawing (light = day, dark = evening).
    var inks: [ThemeColor] {
        switch self {
        case .bluete: BlossomScene.inks
        case .seoul: SeoulScene.inks
        case .jeju: JejuScene.inks
        case .busan: BusanScene.inks
        case .herbst: HerbstScene.inks
        case .winter: WinterScene.inks
        case .boseong: BoseongScene.inks
        case .gyeongju: GyeongjuScene.inks
        }
    }

    fileprivate func draw(top: GraphicsContext, bottom: GraphicsContext) {
        switch self {
        case .bluete: BlossomScene.draw(top: top, bottom: bottom)
        case .seoul: SeoulScene.draw(top: top, bottom: bottom)
        case .jeju: JejuScene.draw(top: top, bottom: bottom)
        case .busan: BusanScene.draw(top: top, bottom: bottom)
        case .herbst: HerbstScene.draw(top: top, bottom: bottom)
        case .winter: WinterScene.draw(top: top, bottom: bottom)
        case .boseong: BoseongScene.draw(top: top, bottom: bottom)
        case .gyeongju: GyeongjuScene.draw(top: top, bottom: bottom)
        }
    }
}

/// Draws a backdrop once into its own layer: it has no changing input, so scrolling, typing and
/// new content in front of it do not draw it again. Also usable small, as a preview.
struct BackdropView: View {
    let backdrop: Backdrop

    var body: some View {
        Canvas { context, size in
            // The scenes are drawn 390 units wide: `top` counts down from the top edge, `bottom`
            // counts up (negative y) from the bottom edge.
            var top = context
            top.scaleBy(x: size.width / 390, y: size.width / 390)
            var bottom = context
            bottom.translateBy(x: 0, y: size.height)
            bottom.scaleBy(x: size.width / 390, y: size.width / 390)
            backdrop.draw(top: top, bottom: bottom)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// The screen background of the current design: its colour and, unless the learner asked for
/// less transparency or more contrast, its backdrop.
struct ThemeBackground: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        ZStack {
            theme.background
            if let backdrop = theme.backdrop, !reduceTransparency, contrast != .increased {
                BackdropView(backdrop: backdrop)
            }
        }
    }
}

// MARK: Drawing helpers

extension GraphicsContext {
    func fill(_ path: Path, _ ink: ThemeColor) {
        fill(path, with: .color(ink.color))
    }

    func line(_ path: Path, _ ink: ThemeColor, width: CGFloat) {
        stroke(path, with: .color(ink.color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    func dot(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ ink: ThemeColor) {
        fill(BlossomPath.dot(at: CGPoint(x: x, y: y), radius: radius), ink)
    }

    func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ ink: ThemeColor, round: CGFloat = 0) {
        fill(Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: round), ink)
    }

    /// A flat cloud of three bumps on a straight base, `width` wide, standing on `y`.
    func cloud(_ x: CGFloat, _ y: CGFloat, width: CGFloat, _ ink: ThemeColor) {
        let h = width * 0.22
        box(x, y - h, width, h, ink, round: h / 2)
        dot(x + width * 0.36, y - h * 0.95, width * 0.17, ink)
        dot(x + width * 0.6, y - h * 0.8, width * 0.13, ink)
    }
}

extension Path {
    /// A soft line through the points (Catmull-Rom).
    static func smooth(_ points: [(x: CGFloat, y: CGFloat)]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: CGPoint(x: first.x, y: first.y))
        for index in 0..<(points.count - 1) {
            let before = points[max(index - 1, 0)], from = points[index]
            let to = points[index + 1], after = points[min(index + 2, points.count - 1)]
            path.addCurve(
                to: CGPoint(x: to.x, y: to.y),
                control1: CGPoint(x: from.x + (to.x - before.x) / 6, y: from.y + (to.y - before.y) / 6),
                control2: CGPoint(x: to.x - (after.x - from.x) / 6, y: to.y - (after.y - from.y) / 6)
            )
        }
        return path
    }

    /// Land or water below a soft line, down to `floor`.
    static func ground(_ points: [(x: CGFloat, y: CGFloat)], floor: CGFloat = 0) -> Path {
        var path = smooth(points)
        guard let first = points.first, let last = points.last else { return path }
        path.addLine(to: CGPoint(x: last.x, y: floor))
        path.addLine(to: CGPoint(x: first.x, y: floor))
        path.closeSubpath()
        return path
    }

    static func polygon(_ points: [(x: CGFloat, y: CGFloat)]) -> Path {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.x, y: $0.y) })
        path.closeSubpath()
        return path
    }
}

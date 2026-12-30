import SwiftUI

/// Kani as vector shapes in a 100 × 100 box (feet at y = 92). The colours are Kani's own: the same
/// crab in every design, with a dark outline that keeps it apart from light and dark backgrounds.
struct KaniArtwork {
    let mood: MascotMood
    /// 0 = closed, 1 = open (blinking).
    var eyesOpen: Double = 1
    /// Outline width in box units; thicker when the crab is drawn small.
    var line: CGFloat = 2.4
    /// Spots, claw shine and stamens; left out at the size of the progress bar.
    var showsDetails = true

    /// The part of the box below the feet.
    static let footMargin: CGFloat = 0.08

    private static let shell = Color(red: 0.98, green: 0.56, blue: 0.61)
    private static let shellLight = Color(red: 1.0, green: 0.69, blue: 0.71)
    private static let shellDeep = Color(red: 0.93, green: 0.45, blue: 0.53)
    private static let belly = Color(red: 1.0, green: 0.86, blue: 0.84)
    private static let outline = Color(red: 0.50, green: 0.16, blue: 0.28)
    private static let ink = Color(red: 0.24, green: 0.09, blue: 0.17)
    private static let petal = Color(red: 1.0, green: 0.95, blue: 0.97)
    private static let petalLine = Color(red: 0.86, green: 0.40, blue: 0.56)
    private static let pollen = Color(red: 1.0, green: 0.80, blue: 0.35)
    /// Signs next to the crab (z, dots, startle lines): readable on light and dark.
    private static let sign = Color(red: 0.68, green: 0.42, blue: 0.62)

    func draw(in context: GraphicsContext) {
        let pose = Pose(mood)
        if mood == .celebrating { drawPetals(context) }
        drawLegs(context, pose)
        for side in [-1.0, 1.0] { drawArm(context, pose, side) }
        drawBody(context, pose)
        drawFace(context, pose)
        drawBlossom(context, pose)
        for side in [-1.0, 1.0] { drawClaw(context, pose, side) }
        drawSigns(context)
    }

    // MARK: Pose

    private enum Eyes { case open(look: CGSize), arcs, closed, wide }
    private enum Mouth { case smile, laugh, round, slanted, small }

    private struct Pose {
        /// Middle of the shell and half its height.
        var center = CGPoint(x: 50, y: 62)
        var halfHeight: CGFloat = 20
        /// Centre and turn (degrees, 0 = opening up, positive = clockwise) of the claws.
        var leftClaw = (at: CGPoint(x: 15, y: 40), turn: 14.0)
        var rightClaw = (at: CGPoint(x: 85, y: 40), turn: -14.0)
        var eyes = Eyes.open(look: .zero)
        var mouth = Mouth.smile
        var blossom = (at: CGPoint(x: 60.5, y: 38), turn: 14.0)
        /// How far the feet stand apart (1 = normal) and how high they hang.
        var feet: CGFloat = 92

        init(_ mood: MascotMood) {
            switch mood {
            case .idle: break
            case .happy:
                center.y = 61
                leftClaw = (CGPoint(x: 16, y: 30), 22)
                rightClaw = (CGPoint(x: 84, y: 30), -22)
                eyes = .arcs
                mouth = .laugh
            case .oops:
                center.y = 60
                leftClaw = (CGPoint(x: 14, y: 50), -38)
                rightClaw = (CGPoint(x: 86, y: 50), 38)
                eyes = .wide
                mouth = .round
                blossom = (CGPoint(x: 64, y: 29), 34)
            case .sleeping:
                center.y = 71
                halfHeight = 18
                leftClaw = (CGPoint(x: 17, y: 80), 62)
                rightClaw = (CGPoint(x: 83, y: 80), -62)
                eyes = .closed
                mouth = .small
                blossom = (CGPoint(x: 62, y: 50), 24)
            case .celebrating:
                center.y = 57
                leftClaw = (CGPoint(x: 20, y: 18), 8)
                rightClaw = (CGPoint(x: 80, y: 18), -8)
                eyes = .open(look: CGSize(width: 0, height: -1))
                mouth = .laugh
                blossom.at.y = 34
                feet = 87
            case .thinking:
                leftClaw = (CGPoint(x: 15, y: 47), 4)
                rightClaw = (CGPoint(x: 73, y: 81), -50)
                eyes = .open(look: CGSize(width: 1.6, height: -2.2))
                mouth = .slanted
                blossom = (CGPoint(x: 37, y: 39), -14)
            }
        }
    }

    // MARK: Parts

    private func drawLegs(_ context: GraphicsContext, _ pose: Pose) {
        let hip = pose.center.y + pose.halfHeight * 0.55
        for side in [-1.0, 1.0] {
            for (index, leg) in [(hip: 24.0, foot: 35.0), (hip: 18.0, foot: 25.0), (hip: 11.0, foot: 15.0)].enumerated() {
                let foot = pose.feet - Double(2 - index) * 1.2 + (index == 0 ? -1.5 : 0)
                var path = Path()
                path.move(to: CGPoint(x: 50 + side * leg.hip, y: hip))
                path.addQuadCurve(
                    to: CGPoint(x: 50 + side * leg.foot, y: foot),
                    control: CGPoint(x: 50 + side * (leg.foot + 2.5), y: hip + (foot - hip) * 0.25)
                )
                limb(context, path, width: 5, color: Self.shellDeep)
            }
        }
    }

    private func drawArm(_ context: GraphicsContext, _ pose: Pose, _ side: Double) {
        let claw = side < 0 ? pose.leftClaw : pose.rightClaw
        var path = Path()
        path.move(to: CGPoint(x: 50 + side * 24, y: pose.center.y + 1))
        path.addQuadCurve(to: claw.at, control: CGPoint(x: 50 + side * 37, y: max(pose.center.y, claw.at.y) + 1))
        limb(context, path, width: 6.5, color: Self.shellDeep)
    }

    private func limb(_ context: GraphicsContext, _ path: Path, width: CGFloat, color: Color) {
        let round = StrokeStyle(lineWidth: width + 2 * line, lineCap: .round, lineJoin: .round)
        context.stroke(path, with: .color(Self.outline), style: round)
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private func drawBody(_ context: GraphicsContext, _ pose: Pose) {
        let shell = Self.shellPath(center: pose.center, halfHeight: pose.halfHeight)
        context.stroke(shell, with: .color(Self.outline), style: StrokeStyle(lineWidth: 2 * line, lineJoin: .round))
        context.fill(shell, with: .color(Self.shell))
        var inside = context
        inside.clip(to: shell)
        let c = pose.center
        inside.fill(Path(ellipseIn: CGRect(x: c.x - 24, y: c.y + pose.halfHeight * 0.42, width: 48, height: 30)), with: .color(Self.belly))
        inside.fill(Path(ellipseIn: CGRect(x: c.x - 25, y: c.y - pose.halfHeight - 6, width: 36, height: 14)), with: .color(Self.shellLight))
    }

    /// A wide, round shell with the small side points of a flower crab.
    private static func shellPath(center c: CGPoint, halfHeight h: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: c.x - 31, y: c.y - 3))
        path.addCurve(to: CGPoint(x: c.x, y: c.y - h - 1), control1: CGPoint(x: c.x - 27, y: c.y - h * 0.86), control2: CGPoint(x: c.x - 15, y: c.y - h - 1))
        path.addCurve(to: CGPoint(x: c.x + 31, y: c.y - 3), control1: CGPoint(x: c.x + 15, y: c.y - h - 1), control2: CGPoint(x: c.x + 27, y: c.y - h * 0.86))
        path.addCurve(to: CGPoint(x: c.x, y: c.y + h), control1: CGPoint(x: c.x + 29, y: c.y + h * 0.72), control2: CGPoint(x: c.x + 16, y: c.y + h))
        path.addCurve(to: CGPoint(x: c.x - 31, y: c.y - 3), control1: CGPoint(x: c.x - 16, y: c.y + h), control2: CGPoint(x: c.x - 29, y: c.y + h * 0.72))
        path.closeSubpath()
        return path
    }

    private func drawFace(_ context: GraphicsContext, _ pose: Pose) {
        let y = pose.center.y - 1
        for side in [-1.0, 1.0] {
            drawEye(context, pose.eyes, at: CGPoint(x: 50 + side * 11.5, y: y), side: side)
            let cheek = CGRect(x: 50 + side * 21 - 4.5, y: y + 5.5, width: 9, height: 5.6)
            context.fill(Path(ellipseIn: cheek), with: .color(Self.shellDeep))
        }
        drawMouth(context, pose.mouth, at: CGPoint(x: 50, y: y + 7))
    }

    private func drawEye(_ context: GraphicsContext, _ eyes: Eyes, at p: CGPoint, side: Double) {
        let pen = StrokeStyle(lineWidth: max(line, 2.8), lineCap: .round)
        switch eyes {
        case .open(let look):
            let height = 14.5 * max(eyesOpen, 0.12)
            context.fill(Path(ellipseIn: CGRect(x: p.x - 5.8, y: p.y - height / 2, width: 11.6, height: height)), with: .color(Self.ink))
            guard eyesOpen > 0.6 else { return }
            context.fill(BlossomPath.dot(at: CGPoint(x: p.x - 1.4 + look.width, y: p.y - 2.8 + look.height * 0.6), radius: 2.7), with: .color(.white))
            context.fill(BlossomPath.dot(at: CGPoint(x: p.x + 2.1 + look.width * 0.6, y: p.y + 3 + look.height), radius: 1.3), with: .color(.white))
        case .wide:
            context.fill(BlossomPath.dot(at: p, radius: 8.4), with: .color(.white))
            context.stroke(BlossomPath.dot(at: p, radius: 8.4), with: .color(Self.ink), lineWidth: max(line * 0.8, 2))
            context.fill(BlossomPath.dot(at: p, radius: 3.4), with: .color(Self.ink))
        case .arcs, .closed:
            let up = if case .arcs = eyes { -1.0 } else { 1.0 }
            var arc = Path()
            let depth = up < 0 ? 7.0 : 4.6
            arc.move(to: CGPoint(x: p.x - 5.5, y: p.y - up * 2))
            arc.addQuadCurve(to: CGPoint(x: p.x + 5.5, y: p.y - up * 2), control: CGPoint(x: p.x, y: p.y + up * depth))
            context.stroke(arc, with: .color(Self.ink), style: pen)
        }
    }

    private func drawMouth(_ context: GraphicsContext, _ mouth: Mouth, at p: CGPoint) {
        let pen = StrokeStyle(lineWidth: max(line * 0.8, 2), lineCap: .round, lineJoin: .round)
        var path = Path()
        switch mouth {
        case .smile, .small:
            let w = if case .smile = mouth { 4.5 } else { 2.5 }
            path.move(to: CGPoint(x: p.x - w, y: p.y - 0.5))
            path.addQuadCurve(to: CGPoint(x: p.x + w, y: p.y - 0.5), control: CGPoint(x: p.x, y: p.y + w * 1.1))
            context.stroke(path, with: .color(Self.ink), style: pen)
        case .laugh:
            path.move(to: CGPoint(x: p.x - 5.5, y: p.y - 1))
            path.addLine(to: CGPoint(x: p.x + 5.5, y: p.y - 1))
            path.addCurve(to: CGPoint(x: p.x - 5.5, y: p.y - 1), control1: CGPoint(x: p.x + 5, y: p.y + 9), control2: CGPoint(x: p.x - 5, y: p.y + 9))
            path.closeSubpath()
            context.fill(path, with: .color(Color(red: 0.78, green: 0.20, blue: 0.34)))
            context.stroke(path, with: .color(Self.ink), style: pen)
        case .round:
            context.fill(Path(ellipseIn: CGRect(x: p.x - 3, y: p.y - 0.5, width: 6, height: 7.5)), with: .color(Self.ink))
        case .slanted:
            path.move(to: CGPoint(x: p.x - 4, y: p.y + 1.5))
            path.addLine(to: CGPoint(x: p.x + 3, y: p.y))
            context.stroke(path, with: .color(Self.ink), style: pen)
        }
    }

    private func drawBlossom(_ context: GraphicsContext, _ pose: Pose) {
        let at = pose.blossom.at
        let flower = BlossomPath.flower(at: at, radius: 12.5, turn: pose.blossom.turn)
        context.stroke(flower, with: .color(Self.petalLine), style: StrokeStyle(lineWidth: 1.6 * line, lineJoin: .round))
        context.fill(flower, with: .color(Self.petal))
        if showsDetails {
            context.stroke(flower, with: .color(Self.petalLine.opacity(0.55)), lineWidth: 0.9)
            for index in 0..<5 {
                let angle = (Double(index) * 72 + pose.blossom.turn) * .pi / 180
                var stamen = Path()
                stamen.move(to: at)
                stamen.addLine(to: CGPoint(x: at.x + sin(angle) * 6, y: at.y - cos(angle) * 6))
                context.stroke(stamen, with: .color(Self.petalLine.opacity(0.7)), style: StrokeStyle(lineWidth: 1, lineCap: .round))
            }
        }
        context.fill(BlossomPath.dot(at: at, radius: showsDetails ? 3 : 4), with: .color(Self.pollen))
    }

    private func drawClaw(_ context: GraphicsContext, _ pose: Pose, _ side: Double) {
        let claw = side < 0 ? pose.leftClaw : pose.rightClaw
        // Drawn for the right side; the left one is its mirror image.
        let place = CGAffineTransform(translationX: claw.at.x, y: claw.at.y)
            .rotated(by: claw.turn * .pi / 180).scaledBy(x: side, y: 1)
        let path = Self.claw.applying(place)
        context.stroke(path, with: .color(Self.outline), style: StrokeStyle(lineWidth: 2 * line, lineJoin: .round))
        context.fill(path, with: .color(Self.shell))
        if showsDetails {
            let shine = Path(ellipseIn: CGRect(x: 3.6, y: -4, width: 4.6, height: 8)).applying(place)
            context.fill(shine, with: .color(Self.shellLight))
        }
    }

    /// A round pincer, opening up and a little inwards; the outer finger is the bigger one.
    private static let claw: Path = {
        var path = Path()
        path.move(to: CGPoint(x: -2.5, y: 0))
        path.addQuadCurve(to: CGPoint(x: 1.5, y: -14), control: CGPoint(x: 1.5, y: -6))
        path.addCurve(to: CGPoint(x: 12, y: 0), control1: CGPoint(x: 8.5, y: -13.5), control2: CGPoint(x: 12, y: -7))
        path.addCurve(to: CGPoint(x: 0, y: 11), control1: CGPoint(x: 12, y: 7), control2: CGPoint(x: 7, y: 11))
        path.addCurve(to: CGPoint(x: -11.5, y: 0), control1: CGPoint(x: -7, y: 11), control2: CGPoint(x: -11.5, y: 7))
        path.addCurve(to: CGPoint(x: -8, y: -10), control1: CGPoint(x: -11.5, y: -5), control2: CGPoint(x: -10.5, y: -8))
        path.addQuadCurve(to: CGPoint(x: -2.5, y: 0), control: CGPoint(x: -6.5, y: -4))
        path.closeSubpath()
        return path
    }()

    // MARK: Signs

    private func drawSigns(_ context: GraphicsContext) {
        let pen = StrokeStyle(lineWidth: max(line, 2.6), lineCap: .round, lineJoin: .round)
        switch mood {
        case .sleeping:
            for (x, y, s) in [(82.0, 42.0, 9.0), (92.0, 25.0, 6.5)] {
                var z = Path()
                z.move(to: CGPoint(x: x - s / 2, y: y - s / 2))
                z.addLine(to: CGPoint(x: x + s / 2, y: y - s / 2))
                z.addLine(to: CGPoint(x: x - s / 2, y: y + s / 2))
                z.addLine(to: CGPoint(x: x + s / 2, y: y + s / 2))
                context.stroke(z, with: .color(Self.sign), style: pen)
            }
        case .thinking:
            for (x, y, r) in [(72.0, 34.0, 2.4), (80.0, 24.0, 3.4), (90.0, 13.0, 4.8)] {
                context.fill(BlossomPath.dot(at: CGPoint(x: x, y: y), radius: r), with: .color(Self.sign))
            }
        case .oops:
            for (from, to) in [(CGPoint(x: 30, y: 29), CGPoint(x: 25, y: 20)), (CGPoint(x: 41, y: 25), CGPoint(x: 39, y: 14))] {
                var ray = Path()
                ray.move(to: from)
                ray.addLine(to: to)
                context.stroke(ray, with: .color(Self.sign), style: pen)
            }
        case .idle, .happy, .celebrating: break
        }
    }

    private func drawPetals(_ context: GraphicsContext) {
        let petals: [(CGFloat, CGFloat, Double)] = [
            (6, 47, 40), (93, 45, -60), (38, 13, 20), (66, 14, -35), (52, 5, 100), (7, 72, 150), (94, 70, 200),
        ]
        for (x, y, turn) in petals {
            let path = BlossomPath.petal(at: CGPoint(x: x, y: y), length: 8, turn: turn)
            context.stroke(path, with: .color(Self.petalLine), style: StrokeStyle(lineWidth: line * 0.8, lineJoin: .round))
            context.fill(path, with: .color(Color(red: 1.0, green: 0.80, blue: 0.87)))
        }
    }
}

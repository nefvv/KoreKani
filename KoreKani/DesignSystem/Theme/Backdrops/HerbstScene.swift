import SwiftUI

/// Autumn in Seoraksan: rocky peaks, slopes full of round red and golden trees, a small pavilion and
/// a maple branch at the top. In the evening the slopes glow in dark reds.
enum HerbstScene {
    private static let sun = ThemeColor(0xFFEBC4, dark: 0x4B3A2A)
    private static let cloud = ThemeColor(0xFFFEFB, dark: 0x33241E)
    private static let rockFar = ThemeColor(0xF3E3DB, dark: 0x33241F)
    private static let rock = ThemeColor(0xEAD6CD, dark: 0x3C2A24)
    private static let slope = ThemeColor(0xF8DCBF, dark: 0x46301F)
    private static let red = ThemeColor(0xF7C3B0, dark: 0x5F2B20)
    private static let orange = ThemeColor(0xFBD0A2, dark: 0x5F3A1C)
    private static let gold = ThemeColor(0xFBE2A2, dark: 0x574419)
    private static let ground = ThemeColor(0xF6E7C6, dark: 0x3F3320)
    private static let groundNear = ThemeColor(0xEFDDB4, dark: 0x352B1B)
    private static let wood = ThemeColor(0xDFC8B4, dark: 0x4F3B2F)
    private static let roof = ThemeColor(0xD3CFD2, dark: 0x453C40)
    private static let wall = ThemeColor(0xFFF6E8, dark: 0x4C3B2E)

    static let inks = [sun, cloud, rockFar, rock, slope, red, orange, gold, ground, groundNear, wood, roof, wall]

    static func draw(top: GraphicsContext, bottom: GraphicsContext) {
        top.dot(70, 78, 27, sun)
        top.cloud(82, 104, width: 74, cloud)
        drawBranch(top)
        bottom.cloud(236, -290, width: 78, cloud)
        // The jagged ridge of Seoraksan.
        bottom.fill(.polygon([
            (-20, -190), (22, -226), (48, -212), (82, -252), (104, -232), (128, -262), (150, -236), (184, -218), (222, -246),
            (246, -224), (282, -258), (306, -234), (342, -248), (372, -216), (410, -228), (410, -100), (-20, -100),
        ]), rockFar)
        bottom.fill(.polygon([
            (-20, -168), (36, -196), (64, -182), (104, -218), (128, -190), (170, -178), (214, -206), (240, -188), (286, -214),
            (318, -184), (356, -198), (410, -172), (410, -90), (-20, -90),
        ]), rock)
        bottom.fill(.ground([(-20, -150), (60, -164), (150, -138), (240, -150), (330, -166), (410, -148)]), slope)
        let far: [(CGFloat, CGFloat, CGFloat, Int)] = [
            (4, -142, 17, 0), (34, -152, 18, 1), (66, -150, 17, 2), (96, -140, 18, 0), (128, -132, 16, 1), (222, -134, 16, 2),
            (252, -142, 18, 0), (284, -150, 18, 1), (318, -154, 19, 2), (350, -150, 18, 0), (382, -142, 18, 1),
        ]
        for t in far { bottom.dot(t.0, t.1, t.2, [red, orange, gold][t.3]) }
        bottom.fill(.ground([(-20, -116), (90, -112), (190, -96), (300, -108), (410, -118)]), ground)
        drawPavilion(bottom, x: 176, y: -98)
        let near: [(CGFloat, CGFloat, CGFloat, Int)] = [(38, -92, 28, 1), (84, -80, 22, 0), (308, -84, 24, 2), (352, -96, 30, 0)]
        for t in near {
            bottom.box(t.0 - 2.5, t.1 + t.2 * 0.5, 5, t.2 * 1.1, wood, round: 2)
            bottom.dot(t.0, t.1, t.2, [red, orange, gold][t.3])
            bottom.dot(t.0 - t.2 * 0.62, t.1 + t.2 * 0.3, t.2 * 0.6, [red, orange, gold][t.3])
            bottom.dot(t.0 + t.2 * 0.62, t.1 + t.2 * 0.34, t.2 * 0.56, [red, orange, gold][t.3])
        }
        bottom.fill(.ground([(-20, -46), (100, -54), (220, -34), (320, -44), (410, -52)]), groundNear)
        let fallen: [(CGFloat, CGFloat, Double, Int)] = [(46, -30, 20, 0), (118, -36, 80, 1), (182, -16, -30, 2), (246, -24, 45, 0), (330, -28, -60, 1), (372, -14, 10, 2)]
        for l in fallen { maple(bottom, l.0, l.1, 8, turn: l.2, [red, orange, gold][l.3]) }
    }

    private static func drawPavilion(_ c: GraphicsContext, x: CGFloat, y: CGFloat) {
        c.box(x - 28, y - 4, 56, 6, wood, round: 2)
        c.box(x - 22, y - 26, 44, 22, wall)
        for post in [-22.0, -8, 5, 18] { c.box(x + post, y - 28, 4, 25, wood) }
        roofShape(c, x: x, y: y - 26, width: 78, height: 18)
        c.box(x - 4, y - 50, 8, 8, wood, round: 2)
    }

    /// A tiled roof whose corners curve up.
    private static func roofShape(_ c: GraphicsContext, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
        var path = Path()
        path.move(to: CGPoint(x: x - width / 2, y: y - 5))
        path.addQuadCurve(to: CGPoint(x: x - width * 0.2, y: y - height), control: CGPoint(x: x - width * 0.26, y: y - 5))
        path.addLine(to: CGPoint(x: x + width * 0.2, y: y - height))
        path.addQuadCurve(to: CGPoint(x: x + width / 2, y: y - 5), control: CGPoint(x: x + width * 0.26, y: y - 5))
        path.addQuadCurve(to: CGPoint(x: x - width / 2, y: y - 5), control: CGPoint(x: x, y: y + 5))
        c.fill(path, roof)
    }

    private static func drawBranch(_ c: GraphicsContext) {
        c.line(.smooth([(404, 16), (350, 36), (300, 42), (252, 66)]), wood, width: 5)
        c.line(.smooth([(338, 38), (330, 66), (334, 92)]), wood, width: 3)
        c.line(.smooth([(382, 24), (384, 58), (378, 80)]), wood, width: 3)
        let leaves: [(CGFloat, CGFloat, CGFloat, Double, Int)] = [
            (250, 70, 17, -120, 0), (276, 50, 15, -40, 2), (292, 64, 17, 170, 1), (316, 34, 15, 10, 0), (334, 98, 18, 175, 0),
            (318, 74, 13, -110, 2), (350, 62, 15, 100, 1), (366, 40, 16, 150, 2), (380, 90, 18, 185, 1), (362, 84, 12, -90, 0),
        ]
        for l in leaves { maple(c, l.0, l.1, l.2, turn: l.3, [red, orange, gold][l.4]) }
        for l in [(214.0, 106.0, 9.0, 30.0, 1), (164, 60, 7, -50, 0), (286, 128, 8, 80, 2)] { maple(c, l.0, l.1, l.2, turn: l.3, [red, orange, gold][l.4]) }
    }

    /// A maple leaf with five points; `turn` 0 points up, clockwise.
    private static func maple(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, turn: Double, _ ink: ThemeColor) {
        let tips: [(Double, CGFloat)] = [(-118, 0.72), (-58, 0.92), (0, 1.08), (58, 0.92), (118, 0.72)]
        var path = Path()
        for (index, tip) in tips.enumerated() {
            let angle = (tip.0 - 90) * .pi / 180
            let point = CGPoint(x: cos(angle) * tip.1, y: sin(angle) * tip.1)
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            guard index < tips.count - 1 else { continue }
            let between = ((tip.0 + tips[index + 1].0) / 2 - 90) * .pi / 180
            path.addLine(to: CGPoint(x: cos(between) * 0.56, y: sin(between) * 0.56))
        }
        path.addLine(to: CGPoint(x: 0, y: 0.42))
        path.closeSubpath()
        let place = CGAffineTransform(translationX: x, y: y).rotated(by: turn * .pi / 180).scaledBy(x: r, y: r)
        c.fill(path.applying(place), ink)
        c.line(Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: 0, y: 1.1)) }.applying(place), ink, width: max(1, r * 0.12))
    }
}

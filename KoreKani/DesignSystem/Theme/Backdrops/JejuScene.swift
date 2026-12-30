import SwiftUI

/// Jeju: Hallasan with its crater above the sea, a stone grandfather (dol hareubang) and tangerines on
/// the shore, a tangerine branch at the top. In the evening the moon stands over the sea.
enum JejuScene {
    private static let sun = ThemeColor(0xFFF0CF, dark: 0x4A4A3C)
    private static let cloud = ThemeColor(0xFFFFFF, dark: 0x1A2F2E)
    private static let mountainFar = ThemeColor(0xE0F1EB, dark: 0x183030)
    private static let mountain = ThemeColor(0xCBE6DC, dark: 0x1F3C3A)
    private static let summit = ThemeColor(0xE6F4EF, dark: 0x2D4F4B)
    private static let sea = ThemeColor(0xC4E7EA, dark: 0x173C48)
    private static let seaNear = ThemeColor(0xAEDDE3, dark: 0x1D4855)
    private static let foam = ThemeColor(0xE4F6F6, dark: 0x2A5662)
    private static let field = ThemeColor(0xFBEBB8, dark: 0x40452F)
    private static let grass = ThemeColor(0xCDE8B9, dark: 0x2B4632)
    private static let stone = ThemeColor(0xDCE2E2, dark: 0x3F4C50)
    private static let stoneDark = ThemeColor(0xC6D0D2, dark: 0x2C383C)
    private static let fruit = ThemeColor(0xFBC48F, dark: 0x66411F)
    private static let fruitLight = ThemeColor(0xFDD8AF, dark: 0x6E4A2D)
    private static let leaf = ThemeColor(0xB2DAB0, dark: 0x2F5A40)
    private static let wood = ThemeColor(0xDECFBB, dark: 0x4B4438)

    static let inks = [
        sun, cloud, mountainFar, mountain, summit, sea, seaNear, foam, field, grass, stone, stoneDark, fruit, fruitLight, leaf, wood,
    ]

    static func draw(top: GraphicsContext, bottom: GraphicsContext) {
        top.dot(74, 74, 26, sun)
        top.cloud(84, 102, width: 78, cloud)
        drawBranch(top)
        bottom.cloud(20, -262, width: 80, cloud)
        bottom.cloud(292, -276, width: 70, cloud)
        bottom.fill(.ground([(-20, -176), (30, -196), (70, -182), (250, -176), (318, -204), (366, -186), (410, -196)], floor: -120), mountainFar)
        // Hallasan, wide and flat, with the crater at the top.
        bottom.fill(.ground([(-20, -158), (60, -186), (120, -224), (160, -250), (178, -254), (194, -247), (212, -253), (232, -246), (276, -214), (340, -178), (410, -158)], floor: -120), mountain)
        bottom.fill(.polygon([(147, -243), (160, -250), (178, -254.5), (194, -247), (212, -253.5), (232, -246), (244, -238), (230, -232), (216, -238), (200, -228), (186, -236), (170, -230), (160, -236)]), summit)
        drawSea(bottom)
        bottom.fill(.ground([(-20, -104), (60, -100), (120, -78), (190, -54), (270, -58), (340, -82), (410, -98)]), field)
        bottom.fill(.ground([(-20, -72), (80, -66), (180, -36), (290, -40), (410, -64)]), grass)
        drawStoneGrandfather(bottom, x: 62, y: -66)
        for (x, y, r) in [(318.0, -66.0, 15.0), (346, -70, 16), (372, -68, 14), (333, -90, 14), (360, -93, 14)] { tangerine(bottom, x, y, r) }
    }

    private static func drawSea(_ c: GraphicsContext) {
        c.box(-20, -158, 430, 158, sea)
        c.fill(.ground([(-20, -126), (60, -130), (140, -124), (220, -130), (300, -124), (410, -130)]), seaNear)
        for (x, y, width) in [(150.0, -142.0, 34.0), (262, -146, 26), (46, -144, 24), (170, -108, 40), (244, -94, 30), (300, -112, 28)] {
            c.line(.smooth([(x, y), (x + width * 0.25, y - 3), (x + width * 0.5, y), (x + width * 0.75, y - 3), (x + width, y)]), foam, width: 2.5)
        }
        // A small sailing boat.
        c.fill(.polygon([(222, -148), (222, -172), (238, -150)]), foam)
        c.fill(.polygon([(210, -147), (244, -147), (238, -139), (216, -139)]), fruit)
    }

    private static func tangerine(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r * 0.9, width: 2 * r, height: 1.8 * r)), fruit)
        c.fill(Path(ellipseIn: CGRect(x: x - r * 0.65, y: y - r * 0.62, width: r * 0.7, height: r * 0.5)), fruitLight)
        leafShape(c, from: CGPoint(x: x, y: y - r * 0.82), length: r * 0.85, turn: 62)
    }

    /// A pointed leaf that starts at a point; `turn` 0 points up, clockwise.
    private static func leafShape(_ c: GraphicsContext, from p: CGPoint, length: CGFloat, turn: Double) {
        var path = Path()
        path.move(to: .zero)
        path.addQuadCurve(to: CGPoint(x: 0, y: -1), control: CGPoint(x: 0.55, y: -0.5))
        path.addQuadCurve(to: .zero, control: CGPoint(x: -0.55, y: -0.5))
        let place = CGAffineTransform(translationX: p.x, y: p.y).rotated(by: turn * .pi / 180).scaledBy(x: length, y: length)
        c.fill(path.applying(place), leaf)
    }

    private static func drawBranch(_ c: GraphicsContext) {
        c.line(.smooth([(404, 20), (356, 40), (304, 48), (262, 72)]), wood, width: 6)
        c.line(.smooth([(352, 41), (344, 66), (346, 84)]), wood, width: 3)
        c.line(.smooth([(300, 49), (296, 68), (298, 80)]), wood, width: 3)
        c.line(.smooth([(386, 27), (386, 56), (384, 70)]), wood, width: 3)
        let leaves: [(CGFloat, CGFloat, CGFloat, Double)] = [
            (262, 72, 30, -125), (264, 70, 26, -60), (284, 56, 32, -40), (300, 50, 30, 160), (318, 46, 34, -15), (326, 46, 30, 150),
            (346, 42, 34, 20), (360, 38, 32, 125), (374, 32, 32, -20), (384, 28, 28, 60), (288, 56, 26, -160),
        ]
        for l in leaves { leafShape(c, from: CGPoint(x: l.0, y: l.1), length: l.2, turn: l.3) }
        tangerine(c, 346, 102, 19)
        tangerine(c, 298, 95, 16)
        tangerine(c, 383, 86, 17)
    }

    /// Dol hareubang: hat, big eyes, broad nose, hands on the belly.
    private static func drawStoneGrandfather(_ c: GraphicsContext, x: CGFloat, y: CGFloat) {
        c.box(x - 23, y - 58, 46, 62, stone, round: 13)
        c.box(x - 19, y - 94, 38, 46, stone, round: 15)
        c.box(x - 17, y - 110, 34, 26, stone, round: 11)
        c.box(x - 25, y - 95, 50, 9, stoneDark, round: 4.5)
        for side in [-1.0, 1.0] {
            c.dot(x + side * 8.5, y - 77, 5, stoneDark)
            c.dot(x + side * 8.5, y - 77, 2.4, summit)
        }
        c.box(x - 3.5, y - 77, 7, 14, stoneDark, round: 3.5)
        c.line(.smooth([(x - 5, y - 57), (x, y - 55), (x + 5, y - 57)]), stoneDark, width: 2.2)
        c.line(.smooth([(x - 20, y - 36), (x - 10, y - 30), (x + 5, y - 33)]), stoneDark, width: 5)
        c.line(.smooth([(x + 20, y - 26), (x + 10, y - 18), (x - 5, y - 20)]), stoneDark, width: 5)
    }
}

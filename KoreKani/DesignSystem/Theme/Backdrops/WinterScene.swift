import SwiftUI

/// Winter in a hanok village: snowy roofs, pots of kimchi in the snow, firs, falling flakes and a
/// camellia branch at the top. In the evening the windows are lit.
enum WinterScene {
    private static let sun = ThemeColor(0xFDF1DC, dark: 0x3C4250)
    private static let snow = ThemeColor(0xFFFFFF, dark: 0x36445A)
    private static let flake = ThemeColor(0xDCE8F2, dark: 0x3A4A60)
    private static let mountainFar = ThemeColor(0xE6EEF5, dark: 0x1D2838)
    private static let mountain = ThemeColor(0xD6E3EE, dark: 0x243246)
    private static let ground = ThemeColor(0xE9F1F7, dark: 0x2A384D)
    private static let shade = ThemeColor(0xDAE6F0, dark: 0x223044)
    private static let fir = ThemeColor(0xC5DDD4, dark: 0x22423E)
    private static let roof = ThemeColor(0xC9CFDD, dark: 0x2C3448)
    private static let wall = ThemeColor(0xFBF3E6, dark: 0x4A4438)
    private static let window = ThemeColor(0xFCE3B4, dark: 0x5C4A22)
    private static let wood = ThemeColor(0xD8C8BC, dark: 0x453C3A)
    private static let pot = ThemeColor(0xDDC9BE, dark: 0x4C3A35)
    private static let petal = ThemeColor(0xF9C6CB, dark: 0x672F3D)
    private static let petalLight = ThemeColor(0xFCDADD, dark: 0x5A2B38)
    private static let pollen = ThemeColor(0xFBE3A4, dark: 0x5E4B1F)

    static let inks = [sun, snow, flake, mountainFar, mountain, ground, shade, fir, roof, wall, window, wood, pot, petal, petalLight, pollen]

    static func draw(top: GraphicsContext, bottom: GraphicsContext) {
        top.dot(72, 76, 25, sun)
        drawBranch(top)
        for (x, y, r) in [(24.0, 52.0, 3.0), (122, 40, 2.5), (150, 96, 3.5), (196, 58, 2.5), (232, 120, 3), (54, 128, 3), (104, 142, 2.5), (298, 150, 3), (366, 136, 2.5)] {
            top.dot(x, y, r, flake)
        }
        bottom.fill(.ground([(-20, -190), (50, -224), (110, -200), (180, -236), (250, -206), (320, -232), (410, -196)]), mountainFar)
        bottom.fill(.ground([(-20, -160), (70, -186), (150, -164), (230, -188), (320, -170), (410, -180)]), mountain)
        for (x, y, r) in [(30.0, -262.0, 3.0), (92, -238, 2.5), (146, -270, 3), (214, -254, 2.5), (276, -272, 3), (338, -250, 3), (372, -284, 2.5)] {
            bottom.dot(x, y, r, flake)
        }
        for (x, y, h) in [(14.0, -128.0, 50.0), (46, -124, 42), (352, -128, 54), (384, -124, 44)] { firTree(bottom, x, y, h) }
        bottom.fill(.ground([(-20, -134), (80, -128), (200, -120), (310, -128), (410, -136)]), ground)
        house(bottom, x: 122, y: -108, width: 92)
        house(bottom, x: 258, y: -100, width: 112)
        bottom.fill(.ground([(-20, -84), (90, -92), (200, -76), (300, -84), (410, -92)]), shade)
        for (x, y, s) in [(42.0, -60.0, 17.0), (74, -56, 14), (100, -54, 11)] { kimchiPot(bottom, x, y, s) }
        snowman(bottom, x: 338, y: -52)
        bottom.fill(.ground([(-20, -46), (110, -52), (220, -34), (330, -44), (410, -50)]), ground)
    }

    private static func house(_ c: GraphicsContext, x: CGFloat, y: CGFloat, width: CGFloat) {
        let half = width / 2
        c.box(x - half * 0.78, y - 32, half * 1.56, 34, wall)
        for place in [-0.78, -0.28, 0.2, 0.7] { c.box(x + half * place, y - 32, 4, 34, wood) }
        for place in [-0.62, 0.36] { c.box(x + half * place, y - 24, half * 0.27, 17, window, round: 2) }
        var roofPath = Path()
        roofPath.move(to: CGPoint(x: x - half - 6, y: y - 38))
        roofPath.addQuadCurve(to: CGPoint(x: x - half * 0.55, y: y - 58), control: CGPoint(x: x - half * 0.66, y: y - 40))
        roofPath.addLine(to: CGPoint(x: x + half * 0.55, y: y - 58))
        roofPath.addQuadCurve(to: CGPoint(x: x + half + 6, y: y - 38), control: CGPoint(x: x + half * 0.66, y: y - 40))
        roofPath.addQuadCurve(to: CGPoint(x: x - half - 6, y: y - 38), control: CGPoint(x: x, y: y - 24))
        c.fill(roofPath, roof)
        // Snow on the ridge, running down in soft bumps.
        c.box(x - half * 0.62, y - 64, half * 1.24, 11, snow, round: 5.5)
        for place in [-0.5, -0.2, 0.12, 0.42] { c.dot(x + half * place, y - 53, half * 0.13 + 2, snow) }
    }

    private static func firTree(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ h: CGFloat) {
        for step in 0..<3 {
            let base = y - h * 0.26 * CGFloat(step), half = h * (0.34 - 0.07 * CGFloat(step))
            c.fill(.polygon([(x - half, base), (x, base - h * 0.48), (x + half, base)]), fir)
        }
        c.fill(.polygon([(x - h * 0.09, y - h * 0.82), (x, y - h), (x + h * 0.09, y - h * 0.82)]), snow)
    }

    private static func kimchiPot(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        c.fill(Path(ellipseIn: CGRect(x: x - s * 0.8, y: y - s * 1.7, width: s * 1.6, height: s * 1.9)), pot)
        c.box(x - s * 0.6, y - s * 1.8, s * 1.2, s * 0.34, pot, round: s * 0.12)
        c.box(x - s * 0.66, y - s * 2.08, s * 1.32, s * 0.42, snow, round: s * 0.21)
    }

    private static func snowman(_ c: GraphicsContext, x: CGFloat, y: CGFloat) {
        c.dot(x, y, 19, snow)
        c.dot(x, y - 26, 13, snow)
        c.box(x - 13, y - 18, 26, 6, petal, round: 3)
        c.box(x + 5, y - 15, 6, 15, petal, round: 3)
        for side in [-1.0, 1.0] { c.dot(x + side * 4.5, y - 29, 1.8, roof) }
        c.fill(.polygon([(x - 1, y - 27), (x + 9, y - 24), (x - 1, y - 23)]), window)
    }

    private static func drawBranch(_ c: GraphicsContext) {
        c.line(.smooth([(404, 22), (352, 42), (302, 46), (258, 70)]), wood, width: 6)
        c.line(.smooth([(404, 18), (352, 38), (302, 42), (262, 64)]), snow, width: 3)
        c.line(.smooth([(340, 43), (330, 68), (334, 88)]), wood, width: 3)
        c.line(.smooth([(382, 30), (384, 60), (380, 76)]), wood, width: 3)
        for (x, y, turn) in [(270.0, 58.0, -60.0), (300, 60, 150), (322, 38, 20), (350, 58, 120), (366, 34, -10), (368, 74, -110), (344, 96, 130)] {
            var leaf = Path()
            leaf.move(to: .zero)
            leaf.addQuadCurve(to: CGPoint(x: 0, y: -24), control: CGPoint(x: 12, y: -12))
            leaf.addQuadCurve(to: .zero, control: CGPoint(x: -12, y: -12))
            c.fill(leaf.applying(CGAffineTransform(translationX: x, y: y).rotated(by: turn * .pi / 180)), fir)
        }
        for (x, y, r) in [(254.0, 78.0, 13.0), (306, 50, 12), (334, 98, 16), (380, 86, 15)] {
            for petalIndex in 0..<5 {
                let angle = Double(petalIndex) * 72 * .pi / 180
                c.dot(x + cos(angle) * r * 0.55, y + sin(angle) * r * 0.55, r * 0.6, petalIndex.isMultiple(of: 2) ? petal : petalLight)
            }
            c.dot(x, y, r * 0.34, pollen)
        }
    }
}

import SwiftUI

/// Gyeongju by moonlight: the round royal tombs, the old observatory Cheomseongdae, pink muhly grass
/// in front, a big moon and silk lanterns at the top.
enum GyeongjuScene {
    private static let moon = ThemeColor(0xFFF2D2, dark: 0x4D4650)
    private static let halo = ThemeColor(0xFBF1F0, dark: 0x322A44)
    private static let star = ThemeColor(0xEBDDF5, dark: 0x51456A)
    private static let cloud = ThemeColor(0xFFFFFF, dark: 0x2C253C)
    private static let hillFar = ThemeColor(0xEADFF3, dark: 0x2A2340)
    private static let tombFar = ThemeColor(0xD9E9D6, dark: 0x263a35)
    private static let tomb = ThemeColor(0xCBE2C6, dark: 0x2C453B)
    private static let tombLight = ThemeColor(0xDCEDD5, dark: 0x345044)
    private static let stone = ThemeColor(0xE6E1E4, dark: 0x4A4454)
    private static let stoneDark = ThemeColor(0xD6CFD7, dark: 0x3A3445)
    private static let grass = ThemeColor(0xF5D3E6, dark: 0x4E2B4B)
    private static let grassLight = ThemeColor(0xFAE1EF, dark: 0x5A3355)
    private static let grassDeep = ThemeColor(0xEFC6DE, dark: 0x432441)
    private static let wood = ThemeColor(0xD9CBD3, dark: 0x453A48)
    private static let silkRed = ThemeColor(0xF9C5C2, dark: 0x66303C)
    private static let silkBlue = ThemeColor(0xC3DAF2, dark: 0x28446A)
    private static let gold = ThemeColor(0xFBE3AC, dark: 0x5B4A2A)

    static let inks = [
        moon, halo, star, cloud, hillFar, tombFar, tomb, tombLight, stone, stoneDark, grass, grassLight, grassDeep, wood, silkRed, silkBlue, gold,
    ]

    static func draw(top: GraphicsContext, bottom: GraphicsContext) {
        top.dot(84, 84, 46, halo)
        top.dot(84, 84, 31, moon)
        top.cloud(96, 116, width: 72, cloud)
        for (x, y, r) in [(30.0, 40.0, 3.5), (150, 46, 3), (188, 92, 4), (222, 48, 3), (44, 138, 3), (236, 126, 3)] { sparkle(top, x, y, r * 2) }
        drawLanterns(top)
        for (x, y, r) in [(42.0, -276.0, 3.0), (128, -262, 3.5), (214, -284, 3), (302, -268, 3.5), (364, -288, 3)] { sparkle(bottom, x, y, r * 2) }
        bottom.fill(.ground([(-20, -190), (60, -214), (150, -196), (240, -222), (330, -200), (410, -212)]), hillFar)
        mound(bottom, x: 344, width: 190, height: 100, base: -104, tombFar)
        mound(bottom, x: 40, width: 200, height: 92, base: -104, tombFar)
        mound(bottom, x: 262, width: 196, height: 84, base: -92, tomb)
        bottom.line(.smooth([(196, -136), (226, -158), (262, -168)]), tombLight, width: 6)
        bottom.fill(.ground([(-20, -108), (100, -104), (210, -96), (320, -104), (410, -110)]), tombLight)
        observatory(bottom, x: 118, y: -88)
        // Clouds of pink muhly grass, lighter towards the front.
        for (row, ink) in [grassDeep, grass, grassLight].enumerated() {
            let y = -66 + CGFloat(row) * 24
            bottom.fill(.ground([(-20, y), (100, y - 6), (220, y + 4), (320, y - 4), (410, y - 2)]), ink)
            for index in 0..<11 {
                let x = CGFloat(index) * 41 - 14 + CGFloat(row) * 15
                bottom.dot(x, y + 2 - CGFloat((index * 5 + row * 3) % 7), 17 + CGFloat((index * 3 + row) % 4) * 2, ink)
            }
        }
    }

    /// A royal tomb: a perfectly round grass hill.
    private static func mound(_ c: GraphicsContext, x: CGFloat, width: CGFloat, height: CGFloat, base: CGFloat, _ ink: ThemeColor) {
        c.fill(Path(ellipseIn: CGRect(x: x - width / 2, y: base - height, width: width, height: height * 2)), ink)
    }

    /// Cheomseongdae: a bottle of stone rings with a window and a square top.
    private static func observatory(_ c: GraphicsContext, x: CGFloat, y: CGFloat) {
        var body = Path()
        body.move(to: CGPoint(x: x - 27, y: y))
        body.addCurve(to: CGPoint(x: x - 15, y: y - 82), control1: CGPoint(x: x - 25, y: y - 42), control2: CGPoint(x: x - 15, y: y - 52))
        body.addLine(to: CGPoint(x: x + 15, y: y - 82))
        body.addCurve(to: CGPoint(x: x + 27, y: y), control1: CGPoint(x: x + 15, y: y - 52), control2: CGPoint(x: x + 25, y: y - 42))
        body.closeSubpath()
        c.fill(body, stone)
        for (up, half) in [(12.0, 26.0), (24, 24.6), (36, 22.6), (48, 19.8), (60, 17.2), (72, 15.6)] { c.box(x - half, y - up, half * 2, 1.8, stoneDark) }
        c.box(x - 6, y - 50, 12, 13, stoneDark, round: 1.5)
        c.box(x - 32, y - 3, 64, 8, stoneDark, round: 2)
        c.box(x - 19, y - 88, 38, 7, stoneDark, round: 2)
        c.box(x - 17, y - 95, 34, 7, stone, round: 2)
    }

    private static func sparkle(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        var path = Path()
        path.move(to: CGPoint(x: x, y: y - r))
        for corner in [(r, 0.0), (0, r), (-r, 0), (0, -r)] { path.addQuadCurve(to: CGPoint(x: x + corner.0, y: y + corner.1), control: CGPoint(x: x, y: y)) }
        c.fill(path, star)
    }

    private static func drawLanterns(_ c: GraphicsContext) {
        c.line(.smooth([(404, 14), (350, 30), (300, 32), (256, 46)]), wood, width: 5)
        for (x, y, s) in [(276.0, 42.0, 0.82), (326, 32, 1.12), (374, 24, 0.94)] {
            c.line(Path { $0.move(to: CGPoint(x: x, y: y)); $0.addLine(to: CGPoint(x: x, y: y + 26 * s)) }, wood, width: 1.6)
            // Red silk above blue, as at a Korean wedding.
            let top = y + 26 * s, width = 30 * s, height = 38 * s
            c.box(x - width * 0.32, top - 3 * s, width * 0.64, 6 * s, gold, round: 2)
            c.box(x - width / 2, top, width, height, silkBlue, round: width * 0.3)
            c.box(x - width / 2, top, width, height * 0.5, silkRed, round: width * 0.3)
            c.box(x - width / 2, top + height * 0.28, width, height * 0.24, silkRed)
            c.box(x - width * 0.32, top + height - 3 * s, width * 0.64, 6 * s, gold, round: 2)
            for side in [-0.16, 0.0, 0.16] {
                c.line(Path { $0.move(to: CGPoint(x: x + width * side, y: top + height + 3 * s)); $0.addLine(to: CGPoint(x: x + width * side, y: top + height + 15 * s)) }, gold, width: 1.8)
            }
        }
    }
}

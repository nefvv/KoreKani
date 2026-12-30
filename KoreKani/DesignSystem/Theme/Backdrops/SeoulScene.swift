import SwiftUI

/// Seoul: the palace gate in front of the city and the Namsan hill with its tower, clouds and a
/// pale sun at the top. In the evening the windows and the tower are lit.
enum SeoulScene {
    private static let mountain = ThemeColor(0xE9E8F8, dark: 0x1D1F38)
    private static let city = ThemeColor(0xDCDEF3, dark: 0x252845)
    private static let hill = ThemeColor(0xD6EBDF, dark: 0x20353A)
    private static let hillNear = ThemeColor(0xC6E2D2, dark: 0x274145)
    private static let ground = ThemeColor(0xF3E9E3, dark: 0x2B2B44)
    private static let path = ThemeColor(0xFBF4EE, dark: 0x35344F)
    private static let stone = ThemeColor(0xE4DDDF, dark: 0x3A3A56)
    private static let roof = ThemeColor(0xB2CDD5, dark: 0x2C4A5C)
    private static let roofLight = ThemeColor(0xC2DADF, dark: 0x355465)
    private static let wall = ThemeColor(0xF6C6BC, dark: 0x5A3A4C)
    private static let beam = ThemeColor(0xBFE0CE, dark: 0x33565A)
    private static let window = ThemeColor(0xFFF1D6, dark: 0x604B2A)
    private static let tower = ThemeColor(0xD3D5EC, dark: 0x3C4066)
    private static let sky = ThemeColor(0xFFFFFF, dark: 0x1F213B)
    private static let sun = ThemeColor(0xFFE9D6, dark: 0x4C4A5E)

    static let inks = [
        mountain, city, hill, hillNear, ground, path, stone, roof, roofLight, wall, beam, window, tower, sky, sun,
    ]

    static func draw(top: GraphicsContext, bottom: GraphicsContext) {
        top.dot(318, 92, 32, sun)
        top.cloud(262, 128, width: 84, sky)
        top.cloud(18, 66, width: 96, sky)
        top.cloud(196, 44, width: 60, sky)
        bottom.fill(.ground([(-20, -214), (30, -238), (74, -286), (108, -256), (150, -274), (206, -226), (290, -212), (410, -230)]), mountain)
        drawTowerHill(bottom)
        drawCity(bottom)
        bottom.fill(.ground([(-20, -112), (120, -118), (260, -114), (410, -120)]), ground)
        bottom.fill(.polygon([(118, -114), (162, -114), (214, 0), (66, 0)]), path)
        drawGate(bottom, x: 140, y: -106)
        for (x, y, r) in [(16.0, -112.0, 20.0), (44, -104, 14), (262, -106, 15), (288, -114, 21), (322, -106, 17), (368, -114, 24)] {
            bottom.dot(x, y - r * 0.6, r, hillNear)
            bottom.box(x - r, y - r * 0.6, 2 * r, r * 0.9, hillNear, round: r * 0.4)
        }
    }

    private static func drawTowerHill(_ c: GraphicsContext) {
        // N Seoul Tower: mast, two decks, shaft.
        c.line(.smooth([(312, -330), (312, -296)]), tower, width: 2.5)
        c.box(309, -304, 6, 24, tower, round: 2)
        c.box(299, -284, 26, 9, tower, round: 4)
        c.box(296, -276, 32, 11, tower, round: 5)
        c.box(300, -273, 24, 4, window, round: 2)
        c.fill(.polygon([(307, -266), (317, -266), (320, -200), (304, -200)]), tower)
        c.fill(.ground([(170, -120), (228, -168), (280, -212), (318, -218), (360, -192), (410, -160)]), hill)
    }

    private static func drawCity(_ c: GraphicsContext) {
        let blocks: [(CGFloat, CGFloat, CGFloat)] = [
            (-6, 26, 176), (24, 20, 204), (48, 24, 168), (222, 22, 160), (247, 18, 186), (268, 26, 156), (336, 20, 172), (359, 28, 150),
        ]
        for (index, block) in blocks.enumerated() {
            c.box(block.0, -block.2, block.1, block.2 - 100, city, round: 3)
            for row in 0..<4 where (row + index) % 3 != 0 {
                c.box(block.0 + 5, -block.2 + 9 + CGFloat(row) * 11, 4, 5, window, round: 1)
                c.box(block.0 + block.1 - 9, -block.2 + 9 + CGFloat((row + index) % 4) * 11, 4, 5, window, round: 1)
            }
        }
    }

    /// Gwanghwamun: a stone base with three arches and a two-storey hall.
    private static func drawGate(_ c: GraphicsContext, x: CGFloat, y: CGFloat) {
        c.fill(.polygon([(x - 88, y), (x - 82, y - 46), (x + 82, y - 46), (x + 88, y)]), stone)
        for (dx, width, height) in [(-50.0, 22.0, 28.0), (0, 28, 34), (50, 22, 28)] {
            var arch = Path()
            arch.move(to: CGPoint(x: x + dx - width / 2, y: y))
            arch.addLine(to: CGPoint(x: x + dx - width / 2, y: y - height + width / 2))
            arch.addArc(center: CGPoint(x: x + dx, y: y - height + width / 2), radius: width / 2, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            arch.addLine(to: CGPoint(x: x + dx + width / 2, y: y))
            arch.closeSubpath()
            c.fill(arch, window)
        }
        c.box(x - 84, y - 51, 168, 6, roofLight, round: 2)
        storey(c, x: x, y: y - 51, wallWidth: 128, wallHeight: 22, eaves: 96, ridge: 60, height: 24)
        storey(c, x: x, y: y - 95, wallWidth: 98, wallHeight: 15, eaves: 78, ridge: 44, height: 28)
        c.box(x - 46, y - 141, 92, 5, roofLight, round: 2.5)
    }

    /// One storey: red columns with lit windows between them, a green beam, a roof with raised corners.
    private static func storey(
        _ c: GraphicsContext, x: CGFloat, y: CGFloat, wallWidth: CGFloat, wallHeight: CGFloat,
        eaves: CGFloat, ridge: CGFloat, height: CGFloat
    ) {
        c.box(x - wallWidth / 2, y - wallHeight, wallWidth, wallHeight, wall)
        let step = wallWidth / 7
        for index in 0..<7 {
            c.box(x - wallWidth / 2 + CGFloat(index) * step + 3, y - wallHeight + 6, step - 6, wallHeight - 9, window, round: 1)
        }
        c.box(x - wallWidth / 2 - 3, y - wallHeight - 1, wallWidth + 6, 5, beam)
        let base = y - wallHeight
        var roofPath = Path()
        roofPath.move(to: CGPoint(x: x - eaves, y: base - 7))
        roofPath.addQuadCurve(to: CGPoint(x: x, y: base + 1), control: CGPoint(x: x - eaves * 0.55, y: base + 2))
        roofPath.addQuadCurve(to: CGPoint(x: x + eaves, y: base - 7), control: CGPoint(x: x + eaves * 0.55, y: base + 2))
        roofPath.addQuadCurve(to: CGPoint(x: x + ridge, y: base - height), control: CGPoint(x: x + ridge + 8, y: base - 9))
        roofPath.addLine(to: CGPoint(x: x - ridge, y: base - height))
        roofPath.addQuadCurve(to: CGPoint(x: x - eaves, y: base - 7), control: CGPoint(x: x - ridge - 8, y: base - 9))
        roofPath.closeSubpath()
        c.fill(roofPath, roof)
    }
}

import SwiftUI

/// Kirschblüte: a blossoming branch reaches in from the top right, cherry trees stand on soft hills
/// at the bottom, a few petals float between them. In the evening the moon hangs behind the branch.
enum BlossomScene {
    private static let hillFar = ThemeColor(0xFDEAEF, dark: 0x271C28)
    private static let hillNear = ThemeColor(0xFADDE5, dark: 0x302231)
    private static let meadow = ThemeColor(0xE6F0DC, dark: 0x25302B)
    private static let meadowNear = ThemeColor(0xD8E8CC, dark: 0x2B3A32)
    private static let wood = ThemeColor(0xE0C3C0, dark: 0x4A363F)
    private static let crown = ThemeColor(0xF9CEDA, dark: 0x4B3043)
    private static let crownLight = ThemeColor(0xFCDFE7, dark: 0x5A3A50)
    private static let blossom = ThemeColor(0xF8C3D2, dark: 0x61405A)
    private static let blossomLight = ThemeColor(0xFBD6E0, dark: 0x553650)
    private static let heart = ThemeColor(0xF4B6C8, dark: 0x3E2838)
    private static let moon = ThemeColor(0xFFEDEB, dark: 0x4A3F4C)

    static let inks = [
        hillFar, hillNear, meadow, meadowNear, wood, crown, crownLight, blossom, blossomLight, heart, moon,
    ]

    static func draw(top: GraphicsContext, bottom: GraphicsContext) {
        top.dot(292, 92, 46, moon)
        drawHills(bottom)
        drawBranch(top)
        for (x, y, turn) in [(58.0, 196.0, 30.0), (196, 172, -50), (346, 262, 70), (24, 338, 140), (236, 366, 15), (120, 288, -20)] {
            top.fill(BlossomPath.petal(at: CGPoint(x: x, y: y), length: 11, turn: turn), blossomLight)
        }
        for (x, y, turn) in [(352.0, -330.0, 110.0), (70, -300, -35), (206, -270, 55)] {
            bottom.fill(BlossomPath.petal(at: CGPoint(x: x, y: y), length: 11, turn: turn), blossomLight)
        }
    }

    private static func drawHills(_ c: GraphicsContext) {
        c.fill(.ground([(-20, -170), (60, -214), (150, -196), (250, -172), (330, -206), (410, -190)]), hillFar)
        c.fill(.ground([(-20, -150), (70, -140), (170, -166), (270, -140), (350, -150), (410, -134)]), hillNear)
        tree(c, x: 222, y: -148, size: 0.5)
        tree(c, x: 262, y: -140, size: 0.4)
        c.fill(.ground([(-20, -96), (90, -118), (200, -108), (300, -126), (410, -112)]), meadow)
        tree(c, x: 66, y: -108, size: 1)
        tree(c, x: 330, y: -116, size: 0.78)
        c.fill(.ground([(-20, -52), (110, -70), (240, -52), (330, -62), (410, -76)]), meadowNear)
        for (x, y, turn) in [(38.0, -78.0, 80.0), (96, -88, 100), (142, -80, 60), (292, -90, 110), (350, -86, 75), (180, -36, 95), (66, -40, 70)] {
            c.fill(BlossomPath.petal(at: CGPoint(x: x, y: y), length: 7, turn: turn), blossom)
        }
    }

    /// A round cherry tree standing on (x, y).
    private static func tree(_ c: GraphicsContext, x: CGFloat, y: CGFloat, size s: CGFloat) {
        c.line(.smooth([(x, y + 4), (x - 2 * s, y - 22 * s), (x + 2 * s, y - 50 * s)]), wood, width: 8 * s)
        c.line(.smooth([(x, y - 28 * s), (x + 18 * s, y - 50 * s)]), wood, width: 4.5 * s)
        for (dx, dy, r) in [(-28.0, -58.0, 22.0), (28, -60, 21), (0, -52, 22), (-14, -82, 23), (16, -84, 21)] {
            c.dot(x + dx * s, y + dy * s, r * s, crown)
        }
        c.dot(x - 12 * s, y - 88 * s, 13 * s, crownLight)
        c.dot(x - 26 * s, y - 68 * s, 10 * s, crownLight)
        c.dot(x + 3 * s, y - 94 * s, 9 * s, crownLight)
        for (dx, dy, turn) in [(-32.0, -48.0, 10.0), (-4, -66, 40), (20, -84, 0), (34, -58, 25), (8, -44, 60)] {
            c.fill(BlossomPath.flower(at: CGPoint(x: x + dx * s, y: y + dy * s), radius: 7.5 * s, turn: turn), blossomLight)
            c.dot(x + dx * s, y + dy * s, 1.6 * s, heart)
        }
    }

    private static func drawBranch(_ c: GraphicsContext) {
        c.line(.smooth([(404, 26), (350, 46), (300, 58), (252, 88)]), wood, width: 7)
        c.line(.smooth([(330, 51), (300, 30), (262, 22)]), wood, width: 4)
        c.line(.smooth([(360, 43), (352, 84), (330, 124)]), wood, width: 4.5)
        c.line(.smooth([(296, 60), (290, 88), (274, 112)]), wood, width: 3)
        for (x, y, r) in [(238.0, 96.0, 4.0), (250, 18, 4), (268, 120, 3.6), (324, 136, 4)] { c.dot(x, y, r, heart) }
        let flowers: [(CGFloat, CGFloat, CGFloat, Double)] = [
            (384, 22, 19, 0), (352, 34, 15, 20), (374, 58, 17, 40), (318, 44, 17, 10), (296, 72, 15, 33),
            (258, 82, 14, 8), (290, 24, 14, 50), (264, 26, 10, 12), (350, 78, 15, 5), (334, 116, 14, 28),
            (278, 104, 11, 45), (338, 62, 11, 60),
        ]
        for (index, flower) in flowers.enumerated() {
            let center = CGPoint(x: flower.0, y: flower.1)
            c.fill(BlossomPath.flower(at: center, radius: flower.2, turn: flower.3), index.isMultiple(of: 3) ? blossomLight : blossom)
            c.fill(BlossomPath.dot(at: center, radius: flower.2 * 0.2), heart)
        }
    }
}

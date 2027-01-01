import SwiftUI

/// The tea fields of Boseong: rows of tea bushes curving around the hills, tall cedars, morning mist and
/// a sprig of tea with a white blossom at the top.
enum BoseongScene {
    private static let sun = ThemeColor(0xFFF3C9, dark: 0x40452E)
    private static let mist = ThemeColor(0xFFFFFF, dark: 0x26352A)
    private static let hillFar = ThemeColor(0xE6F1E0, dark: 0x1D2C22)
    private static let hill = ThemeColor(0xD5E9C9, dark: 0x233728)
    private static let row = ThemeColor(0xC6E2B2, dark: 0x2B4530)
    private static let rowLight = ThemeColor(0xDDEFC8, dark: 0x32502F)
    private static let field = ThemeColor(0xE4F1CF, dark: 0x263C26)
    private static let cedar = ThemeColor(0xBEDBC3, dark: 0x1F4232)
    private static let path = ThemeColor(0xF6EBCF, dark: 0x3F3D2C)
    private static let wood = ThemeColor(0xDDCFB6, dark: 0x453F30)
    private static let leaf = ThemeColor(0xC2E0A2, dark: 0x35552C)
    private static let leafLight = ThemeColor(0xD8EDB8, dark: 0x3F6030)
    private static let pollen = ThemeColor(0xFBE39A, dark: 0x5C4D1C)
    private static let hat = ThemeColor(0xF9DFA8, dark: 0x57482A)
    private static let coat = ThemeColor(0xF6CDBB, dark: 0x573326)

    static let inks = [sun, mist, hillFar, hill, row, rowLight, field, cedar, path, wood, leaf, leafLight, pollen, hat, coat]

    static func draw(top: GraphicsContext, bottom: GraphicsContext) {
        top.dot(72, 76, 27, sun)
        top.cloud(86, 104, width: 76, mist)
        drawSprig(top)
        bottom.fill(.ground([(-20, -206), (60, -238), (140, -214), (230, -250), (320, -222), (410, -240)]), hillFar)
        bottom.cloud(30, -214, width: 110, mist)
        bottom.cloud(246, -222, width: 96, mist)
        bottom.fill(.ground([(-20, -176), (70, -196), (160, -178), (260, -204), (340, -192), (410, -200)]), hill)
        for (x, h) in [(18.0, 58.0), (36, 70), (55, 62), (74, 50), (322, 52), (341, 66), (360, 74), (380, 60)] {
            bottom.fill(Path(ellipseIn: CGRect(x: x - h * 0.16, y: -168 - h, width: h * 0.32, height: h)), cedar)
            bottom.box(x - 1.5, -172, 3, 10, wood)
        }
        // Two slopes of tea; the rows follow the slope like waves.
        bottom.fill(.ground([(-20, -150), (80, -172), (180, -160), (290, -128), (410, -104)]), field)
        for index in 0..<7 {
            let down = CGFloat(index) * 19
            bottom.line(.smooth([(-20, -138 + down), (70, -160 + down), (170, -148 + down), (270, -118 + down * 0.9), (410, -90 + down * 0.8)]), index.isMultiple(of: 2) ? row : rowLight, width: 12)
        }
        bottom.fill(.ground([(110, 10), (180, -36), (260, -84), (340, -118), (420, -134)]), path)
        bottom.fill(.ground([(134, 10), (200, -34), (276, -78), (350, -108), (420, -124)]), field)
        for index in 0..<6 {
            let down = CGFloat(index) * 19
            bottom.line(.smooth([(158 + down * 1.1, 4), (220 + down * 0.8, -36 + down * 0.35), (290 + down * 0.4, -72 + down * 0.6), (356, -98 + down * 0.8), (420, -112 + down)]), index.isMultiple(of: 2) ? row : rowLight, width: 12)
        }
        picker(bottom, x: 108, y: -98)
        picker(bottom, x: 146, y: -76)
    }

    /// A tea picker with a straw hat, half hidden by the bushes.
    private static func picker(_ c: GraphicsContext, x: CGFloat, y: CGFloat) {
        c.box(x - 8, y - 18, 16, 22, coat, round: 7)
        c.dot(x, y - 20, 5.5, path)
        c.fill(.polygon([(x - 13, y - 21), (x, y - 32), (x + 13, y - 21)]), hat)
    }

    private static func leafShape(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ length: CGFloat, turn: Double, _ ink: ThemeColor) {
        var path = Path()
        path.move(to: .zero)
        path.addQuadCurve(to: CGPoint(x: 0, y: -1), control: CGPoint(x: 0.5, y: -0.45))
        path.addQuadCurve(to: .zero, control: CGPoint(x: -0.5, y: -0.45))
        let place = CGAffineTransform(translationX: x, y: y).rotated(by: turn * .pi / 180).scaledBy(x: length, y: length)
        c.fill(path.applying(place), ink)
    }

    private static func drawSprig(_ c: GraphicsContext) {
        c.line(.smooth([(404, 18), (354, 38), (306, 46), (262, 74)]), wood, width: 5)
        c.line(.smooth([(344, 40), (336, 66), (340, 84)]), wood, width: 3)
        let leaves: [(CGFloat, CGFloat, CGFloat, Double, Bool)] = [
            (262, 74, 40, -115, true), (264, 72, 34, -55, false), (290, 54, 38, 165, true), (302, 47, 38, -20, false), (322, 44, 36, 140, false),
            (336, 41, 38, 12, true), (358, 36, 38, 118, true), (372, 30, 34, -14, false), (386, 25, 40, 160, false), (338, 78, 32, -120, true),
        ]
        for l in leaves { leafShape(c, l.0, l.1, l.2, turn: l.3, l.4 ? leaf : leafLight) }
        for (x, y, r) in [(340.0, 98.0, 17.0), (292, 92, 12)] {
            for index in 0..<5 {
                let angle = (Double(index) * 72 - 90) * .pi / 180
                c.dot(x + cos(angle) * r * 0.62, y + sin(angle) * r * 0.62, r * 0.56, mist)
            }
            c.dot(x, y, r * 0.36, pollen)
        }
    }
}

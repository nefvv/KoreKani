import SwiftUI

/// Busan: the coloured houses of Gamcheon climb the hill above the harbour, with a lighthouse, a
/// fishing boat and gulls. In the evening the windows are lit.
enum BusanScene {
    private static let sun = ThemeColor(0xFFF0C9, dark: 0x4C4A44)
    private static let cloud = ThemeColor(0xFFFFFF, dark: 0x1A2B3D)
    private static let hillFar = ThemeColor(0xDFF0EA, dark: 0x18303A)
    private static let hill = ThemeColor(0xCFE8D6, dark: 0x1F3B3C)
    private static let pink = ThemeColor(0xFAC9D2, dark: 0x5A3A4E)
    private static let yellow = ThemeColor(0xFCE5A6, dark: 0x5B4E38)
    private static let mint = ThemeColor(0xBFE6D3, dark: 0x2D5650)
    private static let blue = ThemeColor(0xB5D9F1, dark: 0x2B4F70)
    private static let peach = ThemeColor(0xFBD2B4, dark: 0x64463A)
    private static let lilac = ThemeColor(0xD9D3F2, dark: 0x453F68)
    private static let window = ThemeColor(0xFFFFFF, dark: 0x634F2C)
    private static let shade = ThemeColor(0xBAD2E0, dark: 0x22364A)
    private static let quay = ThemeColor(0xE1E6EA, dark: 0x33485B)
    private static let sea = ThemeColor(0xBEE1F3, dark: 0x173853)
    private static let foam = ThemeColor(0xE3F3FB, dark: 0x2A5273)

    static let inks = [
        sun, cloud, hillFar, hill, pink, yellow, mint, blue, peach, lilac, window, shade, quay, sea, foam,
    ]
    private static let paints = [pink, yellow, mint, blue, peach, lilac]

    static func draw(top: GraphicsContext, bottom: GraphicsContext) {
        top.dot(326, 84, 28, sun)
        top.cloud(228, 112, width: 88, cloud)
        top.cloud(24, 62, width: 80, cloud)
        for (x, y, s) in [(176.0, 78.0, 9.0), (202, 64, 6.5), (142, 170, 7)] {
            top.line(gull(x, y, s), shade, width: 2.4)
        }
        bottom.fill(.ground([(-20, -190), (70, -206), (150, -196), (240, -250), (320, -296), (410, -284)]), hillFar)
        bottom.fill(.ground([(-20, -166), (80, -180), (170, -196), (260, -240), (330, -262), (410, -250)]), hill)
        drawHouses(bottom)
        drawHarbour(bottom)
    }

    private static func gull(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: x - s, y: y - s * 0.35))
        path.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x - s * 0.4, y: y - s * 0.75))
        path.addQuadCurve(to: CGPoint(x: x + s, y: y - s * 0.35), control: CGPoint(x: x + s * 0.4, y: y - s * 0.75))
        return path
    }

    /// Four rows from the back (top) to the front; each row follows the slope of the hill.
    private static func drawHouses(_ c: GraphicsContext) {
        let widths: [CGFloat] = [34, 28, 40, 30, 36, 26, 42, 32, 38, 30, 34]
        let heights: [CGFloat] = [34, 42, 30, 38, 32, 44, 30, 36, 40, 32, 38]
        for row in 0..<4 {
            var x: CGFloat = [104, 40, -14, -24][row]
            var index = row * 3
            while x < 396 {
                let width = widths[index % widths.count], height = heights[(index + row) % heights.count]
                let slope = max(0, (x + width / 2) / 390) * [96, 74, 44, 10][row]
                let floor = [-128, -118, -112, -100][row] - slope
                house(c, x: x, floor: floor, width: width, height: height, paint: paints[(index * 5 + row) % paints.count], kind: (index + row) % 4)
                x += width + [1, 3, 1, 2][index % 4]
                index += 1
            }
        }
    }

    private static func house(
        _ c: GraphicsContext, x: CGFloat, floor: CGFloat, width: CGFloat, height: CGFloat, paint: ThemeColor, kind: Int
    ) {
        c.box(x, floor - height, width, height + 30, paint, round: 2)
        switch kind {
        case 0: // flat roof with a water tank
            c.box(x + width * 0.6, floor - height - 7, 9, 8, blue, round: 2)
            c.box(x - 1, floor - height - 2, width + 2, 4, quay, round: 1)
        case 1: // gable
            c.fill(.polygon([(x - 2, floor - height + 1), (x + width / 2, floor - height - 12), (x + width + 2, floor - height + 1)]), shade)
        default:
            c.box(x - 1, floor - height - 2, width + 2, 4, quay, round: 1)
        }
        let count = width > 33 ? 3 : 2
        let step = width / CGFloat(count)
        for column in 0..<count {
            c.box(x + CGFloat(column) * step + step / 2 - 3.5, floor - height + 9, 7, 8, window, round: 1)
        }
    }

    private static func drawHarbour(_ c: GraphicsContext) {
        c.box(-20, -106, 430, 14, quay)
        c.box(-20, -94, 430, 94, sea)
        for (x, y, width) in [(24.0, -72.0, 34.0), (176, -78, 30), (270, -44, 40), (90, -32, 36), (196, -20, 28), (330, -70, 26)] {
            c.line(.smooth([(x, y), (x + width * 0.25, y - 3), (x + width * 0.5, y), (x + width * 0.75, y - 3), (x + width, y)]), foam, width: 2.5)
        }
        // Lighthouse on the pier.
        c.fill(.ground([(322, -84), (345, -92), (410, -92)], floor: -76), quay)
        c.fill(.polygon([(351, -90), (355, -146), (369, -146), (373, -90)]), window)
        c.fill(.polygon([(352.4, -110), (353.8, -128), (370.2, -128), (371.6, -110)]), pink)
        c.box(351, -150, 22, 5, shade, round: 2)
        c.box(356, -162, 12, 13, yellow, round: 2)
        c.fill(.polygon([(353, -161), (362, -171), (371, -161)]), pink)
        // Fishing boat.
        c.line(.smooth([(118, -92), (118, -118)]), shade, width: 2.5)
        c.fill(.polygon([(120, -117), (134, -111), (120, -106)]), yellow)
        c.box(94, -102, 22, 15, window, round: 3)
        c.box(98, -98, 6, 6, shade, round: 1)
        c.fill(.polygon([(74, -88), (144, -88), (134, -69), (84, -69)]), pink)
        c.box(76, -82, 65, 4, window)
    }
}

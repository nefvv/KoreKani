import SwiftUI

/// The cherry tree of the games screen (R31.5): one flower per "Blüte", with buds next to open. Bare
/// twigs at 0, full blossom at `fullBlossom`; after that petals gather on the grass.
/// Decorative; the screen says the number as text.
struct BlossomTreeView: View {
    let blossoms: Int
    var height: CGFloat = 180

    /// From here on every flower is open.
    nonisolated static let fullBlossom = 150

    private static let wood = ThemeColor(0x9A7468, dark: 0xA98A82)
    private static let bud = ThemeColor(0xE98BA9, dark: 0xE98BA9)
    private static let flower = ThemeColor(0xFBC0D1, dark: 0xF7B4C9)
    private static let flowerDeep = ThemeColor(0xF6A6BE, dark: 0xEC98B4)
    private static let heart = ThemeColor(0xD9567F, dark: 0xB23C63)
    private static let cloud = ThemeColor(0xFBD3DF, dark: 0x7C4A62)
    private static let grass = ThemeColor(0xC3DFB6, dark: 0x3E5A42)

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / BlossomTree.size.width, size.height / BlossomTree.size.height)
            var c = context
            c.translateBy(x: (size.width - BlossomTree.size.width * scale) / 2, y: size.height - BlossomTree.size.height * scale)
            c.scaleBy(x: scale, y: scale)
            draw(c)
        }
        .frame(height: height)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func draw(_ c: GraphicsContext) {
        let tree = BlossomTree.shared
        let open = min(max(blossoms, 0), Self.fullBlossom)
        // Buds run ahead of the flowers: a few after the first game, none on a bare or full tree.
        let buds = min(max(blossoms, 0) * 3, 24)

        c.fill(Path(ellipseIn: CGRect(x: 38, y: 166, width: 188, height: 16)), Self.grass)
        for petal in tree.fallen.prefix(max(0, blossoms - 60) / 4) {
            c.fill(BlossomPath.petal(at: petal.at, length: 5, turn: petal.turn), Self.flowerDeep)
        }
        // A soft crown behind the flowers that fills out in the second half.
        let fullness = min(1, max(0, Double(open - 30) / 90))
        if fullness > 0 {
            for spot in tree.flowers.prefix(open) where spot.isCrown {
                c.fill(BlossomPath.dot(at: spot.at, radius: 15 * fullness), Self.cloud)
            }
        }
        for branch in tree.branches { c.line(branch.path, Self.wood, width: branch.width) }
        for spot in tree.flowers.dropFirst(open).prefix(buds) {
            c.fill(BlossomPath.dot(at: spot.at, radius: 2.3), Self.bud)
        }
        for (index, spot) in tree.flowers.prefix(open).enumerated() {
            c.fill(BlossomPath.flower(at: spot.at, radius: spot.radius, turn: spot.turn), index.isMultiple(of: 3) ? Self.flowerDeep : Self.flower)
            c.fill(BlossomPath.dot(at: spot.at, radius: 1.2), Self.heart)
        }
    }
}

/// The fixed shape of the tree, grown once from constant angles: every start shows the same tree, and
/// flower number n always opens at the same place.
private struct BlossomTree {
    struct Branch { let path: Path, width: CGFloat }
    struct Spot { let at: CGPoint, radius: CGFloat, turn: Double, isCrown: Bool }

    static let size = CGSize(width: 260, height: 184)
    static let shared = BlossomTree()

    private(set) var branches: [Branch] = []
    private(set) var flowers: [Spot] = []
    private(set) var fallen: [Spot] = []
    private var state: UInt64 = 20_261_230

    private init() {
        let root = CGPoint(x: 132, y: 174), fork = CGPoint(x: 128, y: 126)
        branches.append(Branch(path: Path.smooth([(root.x + 2, root.y), (root.x + 5, 154), (fork.x, fork.y)]), width: 13))
        for (angle, length) in [(-58.0, 44.0), (-22, 38), (14, 40), (54, 45)] {
            grow(from: fork, angle: angle, length: length, width: 7.5, depth: 0)
        }
        // Spread the opening order over the whole crown, and keep exactly as many spots as needed.
        for index in stride(from: flowers.count - 1, to: 0, by: -1) {
            flowers.swapAt(index, Int(unit() * Double(index + 1)))
        }
        flowers = Array(flowers.prefix(BlossomTreeView.fullBlossom))
        for _ in 0..<40 {
            let at = CGPoint(x: 52 + unit() * 160, y: 169 + unit() * 9)
            fallen.append(Spot(at: at, radius: 0, turn: unit() * 360, isCrown: false))
        }
    }

    /// - Parameter angle: degrees from straight up, clockwise.
    private mutating func grow(from start: CGPoint, angle: Double, length: Double, width: CGFloat, depth: Int) {
        let radians = angle * .pi / 180
        let end = CGPoint(x: start.x + sin(radians) * length, y: start.y - cos(radians) * length)
        let bend = (unit() - 0.5) * length * 0.3
        let middle = CGPoint(x: (start.x + end.x) / 2 + cos(radians) * bend, y: (start.y + end.y) / 2 + sin(radians) * bend)
        branches.append(Branch(path: Path.smooth([(start.x, start.y), (middle.x, middle.y), (end.x, end.y)]), width: width))
        if depth >= 1 {
            for part in [0.45, 0.75, 1.0] {
                let at = CGPoint(
                    x: start.x + (end.x - start.x) * part + (unit() - 0.5) * 9,
                    y: start.y + (end.y - start.y) * part + (unit() - 0.5) * 9
                )
                flowers.append(Spot(at: at, radius: 5.8 + unit() * 2.4, turn: unit() * 72, isCrown: part > 0.7))
            }
        }
        guard depth < 3 else { return }
        for side in [-1.0, 1.0] {
            // Twigs level out towards the sides, like an old cherry tree.
            let next = min(max(angle + side * (17 + unit() * 16), -82), 82)
            grow(from: end, angle: next, length: length * (0.64 + unit() * 0.16), width: max(width * 0.62, 1.6), depth: depth + 1)
        }
    }

    /// The next value of a fixed sequence in 0..<1.
    private mutating func unit() -> Double {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double(state >> 33) / Double(1 << 31)
    }
}

#if DEBUG
#Preview("Cherry tree") {
    ScrollView {
        ForEach([0, 3, 15, 50, 100, 150, 300], id: \.self) { BlossomTreeView(blossoms: $0) }
    }
    .themedScreen()
}
#endif

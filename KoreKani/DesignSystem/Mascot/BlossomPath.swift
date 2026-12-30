import SwiftUI

/// The five-petal cherry blossom shared by Kani, the cherry tree and the Kirschblüte backdrop.
enum BlossomPath {
    /// One petal of length 1 from the origin upwards, with the notch of a cherry petal.
    static let petal: Path = {
        var path = Path()
        path.move(to: .zero)
        path.addCurve(to: CGPoint(x: 0.26, y: -0.93), control1: CGPoint(x: 0.3, y: -0.16), control2: CGPoint(x: 0.56, y: -0.62))
        path.addCurve(to: CGPoint(x: 0, y: -0.86), control1: CGPoint(x: 0.17, y: -1.03), control2: CGPoint(x: 0.06, y: -0.98))
        path.addCurve(to: CGPoint(x: -0.26, y: -0.93), control1: CGPoint(x: -0.06, y: -0.98), control2: CGPoint(x: -0.17, y: -1.03))
        path.addCurve(to: .zero, control1: CGPoint(x: -0.56, y: -0.62), control2: CGPoint(x: -0.3, y: -0.16))
        path.closeSubpath()
        return path
    }()

    private static let unitFlower: Path = {
        var path = Path()
        for index in 0..<5 {
            path.addPath(petal.applying(CGAffineTransform(rotationAngle: Double(index) * 2 * .pi / 5)))
        }
        return path
    }()

    /// - Parameter turn: rotation in degrees.
    static func flower(at center: CGPoint, radius: CGFloat, turn: Double = 0) -> Path {
        unitFlower.applying(placed(center, radius, turn))
    }

    /// A single loose petal.
    static func petal(at center: CGPoint, length: CGFloat, turn: Double) -> Path {
        petal.applying(placed(center, length, turn))
    }

    static func dot(at center: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    private static func placed(_ center: CGPoint, _ scale: CGFloat, _ turn: Double) -> CGAffineTransform {
        CGAffineTransform(translationX: center.x, y: center.y).rotated(by: turn * .pi / 180).scaledBy(x: scale, y: scale)
    }
}

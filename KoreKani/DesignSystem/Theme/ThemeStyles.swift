import SwiftUI

/// How a design draws its cards (R22.2).
struct CardStyle: Sendable, Equatable {
    enum Shadow: Sendable, Equatable {
        case none
        /// A faint glow in the accent colour (Seoul bei Nacht).
        case glow
        /// A hard, unblurred copy of the shape offset by this many points (Pop).
        case hardOffset(CGFloat)
    }

    var cornerRadius: CGFloat
    /// 0 = no border line.
    var borderWidth: CGFloat
    var shadow: Shadow

    /// Pastel designs: soft card with a fine line, so it stands clear of the backdrop.
    static let pastel = CardStyle(cornerRadius: 24, borderWidth: 1, shadow: .none)
    /// Garten: soft filled card.
    static let soft = CardStyle(cornerRadius: 24, borderWidth: 0, shadow: .none)
    /// Hanji: surface with a 1 pt border.
    static let outlined = CardStyle(cornerRadius: 8, borderWidth: 1, shadow: .none)
    /// Seoul bei Nacht: surface, 1 pt border, faint accent glow.
    static let glowing = CardStyle(cornerRadius: 20, borderWidth: 1, shadow: .glow)
    /// Pop: 3 pt ink border, hard 4 pt offset shadow.
    static let hard = CardStyle(cornerRadius: 18, borderWidth: 3, shadow: .hardOffset(4))
    /// Taegeuk: hairline border, no shadow.
    static let hairline = CardStyle(cornerRadius: 12, borderWidth: 1, shadow: .none)
}

/// How a design draws its buttons (R22.2).
struct ButtonLook: Sendable, Equatable {
    enum Shape: Sendable, Equatable {
        case capsule
        case rounded(CGFloat)
    }

    enum Shadow: Sendable, Equatable {
        case none
        case glow
        case hardOffset(CGFloat)
    }

    var shape: Shape
    var shadow: Shadow
    /// Pop draws a 3 pt ink outline.
    var outlineWidth: CGFloat
    /// Taegeuk fills primary buttons with the ink (text) colour instead of the accent.
    var inkFilled: Bool

    static let capsule = ButtonLook(shape: .capsule, shadow: .none, outlineWidth: 0, inkFilled: false)
    static let hanji = ButtonLook(shape: .rounded(6), shadow: .none, outlineWidth: 0, inkFilled: false)
    static let glow = ButtonLook(shape: .rounded(16), shadow: .glow, outlineWidth: 0, inkFilled: false)
    static let pop = ButtonLook(shape: .rounded(14), shadow: .hardOffset(4), outlineWidth: 3, inkFilled: false)
    static let ink = ButtonLook(shape: .rounded(14), shadow: .none, outlineWidth: 0, inkFilled: true)
}

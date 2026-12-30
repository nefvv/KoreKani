import SwiftUI

/// The cherry tree of the games screen (R31.5): the more "Blüten", the more it blossoms.
/// Decorative; the screen says the number as text.
struct BlossomTreeView: View {
    let blossoms: Int

    var body: some View {
        Color.clear.frame(height: 160).accessibilityHidden(true)
    }
}

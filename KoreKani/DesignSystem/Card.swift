import SwiftUI

/// A rounded container on the grouped secondary background (design §8). Use for the Home
/// cards, lesson card sections and feedback panels; use `Form`/`List` for settings and lists.
struct Card<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

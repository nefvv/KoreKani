import SwiftUI
import KoreanCore

extension WordClass {
    /// "Nomen", "Verb", … (R4.3).
    var displayName: LocalizedStringResource {
        switch self {
        case .noun: LocalizedStringResource("wordclass.noun")
        case .pronoun: LocalizedStringResource("wordclass.pronoun")
        case .verb: LocalizedStringResource("wordclass.verb")
        case .adjective: LocalizedStringResource("wordclass.adjective")
        case .adverb: LocalizedStringResource("wordclass.adverb")
        case .number: LocalizedStringResource("wordclass.number")
        case .determiner: LocalizedStringResource("wordclass.determiner")
        case .expression: LocalizedStringResource("wordclass.expression")
        case .particle: LocalizedStringResource("wordclass.particle")
        case .ending: LocalizedStringResource("wordclass.ending")
        }
    }
}

/// The word class as a neutral capsule chip.
struct WordClassChip: View {
    let wordClass: WordClass
    @Environment(\.theme) private var theme

    var body: some View {
        Text(wordClass.displayName)
            .font(.caption.weight(.medium))
            .foregroundStyle(theme.secondaryText)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(theme.background, in: Capsule())
            .overlay(Capsule().strokeBorder(theme.border, lineWidth: 1))
    }
}

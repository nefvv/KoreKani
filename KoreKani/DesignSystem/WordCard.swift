import SwiftUI
import KoreanCore

extension ContentItem {
    /// The accepted meanings other than the primary one, for "Auch: …" (R4.3). In content order,
    /// without duplicates.
    func otherMeanings(for locale: String) -> [String] {
        let meaning = meaning(for: locale)
        var seen: Set<String> = [meaning.primary]
        return meaning.accepted.filter { seen.insert($0).inserted }
    }

    /// The examples shown on the lesson card and in the detail: at most 2 (R4.3).
    var shownExamples: [Example] {
        Array((examples ?? []).prefix(2))
    }
}

/// The content of a lesson card (R4.3), also the top part of the word detail (R7.3): the Korean
/// word (large), the primary meaning, "Auch: …", the word class chip, the note, and up to two
/// example sentences with translation, collapsed behind "Beispiel anzeigen".
///
/// No background or scroll view of its own: the lesson flow and the detail place it.
struct WordCard: View {
    let item: ContentItem
    /// `model.content.locale`.
    let locale: String
    @Environment(\.theme) private var theme
    @State private var showsExamples: Bool

    /// - Parameter examplesExpanded: the examples start collapsed (R4.3) unless this is true.
    init(item: ContentItem, locale: String, examplesExpanded: Bool = false) {
        self.item = item
        self.locale = locale
        _showsExamples = State(initialValue: examplesExpanded)
    }

    var body: some View {
        let meaning = item.meaning(for: locale)
        let others = item.otherMeanings(for: locale)
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    KoreanText(item.korean, size: .hero)
                    SpeakButton(text: item.korean)
                }
                VStack(spacing: 8) {
                    Text(meaning.primary)
                        .font(.title2.weight(.semibold))
                        .multilineTextAlignment(.center)
                    if !others.isEmpty {
                        Text("word.also \(others.joined(separator: ", "))")
                            .font(.body)
                            .foregroundStyle(theme.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                    WordClassChip(wordClass: item.wordClass)
                }
                .accessibilityElement(children: .combine)
            }
            .frame(maxWidth: .infinity)

            if let note = meaning.note, !note.isEmpty {
                Card {
                    Label {
                        Text(note)
                    } icon: {
                        Image(systemName: "lightbulb").foregroundStyle(theme.warning)
                    }
                }
            }

            if !item.shownExamples.isEmpty {
                Card {
                    DisclosureGroup(isExpanded: $showsExamples) {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(item.shownExamples.enumerated()), id: \.offset) { _, example in
                                exampleView(example)
                            }
                        }
                        .padding(.top, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    } label: {
                        Text("word.examples.show")
                    }
                }
            }
        }
    }

    private func exampleView(_ example: Example) -> some View {
        HStack(alignment: .top, spacing: 8) {
            exampleText(example)
            Spacer(minLength: 0)
            SpeakButton(text: example.ko)
        }
    }

    private func exampleText(_ example: Example) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            KoreanText(example.ko, size: .body)
                .multilineTextAlignment(.leading)
            if let translation = example.translation[locale] {
                Text(translation).foregroundStyle(theme.secondaryText)
            }
            if let literal = example.literal?[locale] {
                Text("word.literal \(literal)").font(.footnote).foregroundStyle(theme.secondaryText)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview {
    let content = try? ContentLoader.loadBundled(preferredLanguages: ["de"])
    return ScrollView {
        WordCard(item: content!.allItems[0], locale: "de", examplesExpanded: true).padding()
    }
    .themedScreen()
    .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}
#endif

import KoreanCore
import SwiftUI

/// The story of "Lückentext" (R31.9): a short text with several gaps, and the words for them below.
struct StoryGameView: View {
    let round: StoryRound
    let onSelect: (Int) -> Void
    let onPlace: (String) -> Void
    let onCheck: () -> Void
    let onNext: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsTranslation = false

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 4) {
                        Text(round.title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                        if round.isChecked {
                            Text("games.story.detail \(round.correctCount) \(round.gaps.count)", tableName: "Games")
                                .font(.headline)
                        } else {
                            Text("games.story.help", tableName: "Games").foregroundStyle(theme.secondaryText)
                            translationButton
                        }
                    }
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
                    .id(Self.top)
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(round.lines.indices, id: \.self) { index in
                                line(round.lines[index]).id(index)
                                // Large text: the words stand right below the line of the marked gap.
                                if typeSize.isAccessibilitySize, index == selectedLine { bank }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
            }
            .onChange(of: round.selected) {
                guard let line = selectedLine else { return }
                withAnimation(reduceMotion ? nil : .default) {
                    proxy.scrollTo(line, anchor: typeSize.isAccessibilitySize ? .top : .center)
                }
                // VoiceOver stays on the tapped word: read the line of the next gap.
                GameAnnouncer.post(spoken(round.lines[line]))
            }
            .onChange(of: round.isChecked) {
                guard round.isChecked else { return }
                withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo(Self.top, anchor: .top) }
                GameAnnouncer.post(AttributedString(
                    String(localized: "games.story.detail \(round.correctCount) \(round.gaps.count)", table: "Games")
                ))
            }
        }
        .safeAreaInset(edge: .bottom) { bottomBar }
    }

    private static let top = "top"

    /// The line with the gap the next word goes into.
    private var selectedLine: Int? {
        round.selected.flatMap { gap in round.lines.firstIndex { $0.tokens.joined().contains(.gap(gap)) } }
    }

    private var translationButton: some View {
        Button { showsTranslation.toggle() } label: {
            Group {
                if showsTranslation {
                    Text("games.story.hideTranslation", tableName: "Games")
                } else {
                    Text("games.story.showTranslation", tableName: "Games")
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .foregroundStyle(theme.tint)
    }

    // MARK: - Story

    private func line(_ line: StoryRound.Line) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                FlowLayout {
                    ForEach(line.tokens.indices, id: \.self) { index in
                        HStack(spacing: 1) {
                            ForEach(line.tokens[index].indices, id: \.self) { part in
                                switch line.tokens[index][part] {
                                case .text(let text): KoreanText(text, size: .reading).accessibilityHidden(true)
                                case .gap(let gap): gapButton(gap)
                                }
                            }
                        }
                    }
                }
                // The whole line is one element for VoiceOver; only its gaps are elements of their own.
                .background {
                    Color.clear
                        .accessibilityElement()
                        .accessibilityLabel(Text(spoken(line)))
                        .accessibilitySortPriority(1)
                }
                .accessibilityElement(children: .contain)
                if round.isChecked { SpeakButton(text: line.sentence) }
            }
            if showsTranslation || round.isChecked {
                Text(line.translation).font(.callout).foregroundStyle(theme.secondaryText)
            }
        }
    }

    private func gapButton(_ index: Int) -> some View {
        let gap = round.gaps[index]
        return Button { onSelect(index) } label: {
            HStack(spacing: 4) {
                if round.isChecked {
                    Image(systemName: gap.isRight ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(gap.isRight ? theme.success : theme.error)
                    if !gap.isRight, let placed = gap.placed {
                        KoreanText(placed, size: .reading).strikethrough()
                    }
                    KoreanText(gap.answer, size: .reading, weight: .bold)
                } else {
                    KoreanText(gap.placed ?? " ", size: .reading, weight: .semibold)
                }
            }
        }
        .buttonStyle(StoryChipStyle(
            look: round.isChecked ? (gap.isRight ? .right : .wrong) : round.selected == index ? .selected : .gap
        ))
        .disabled(round.isChecked)
        .accessibilityLabel(Text("games.story.gap \(index + 1)", tableName: "Games"))
        .accessibilityValue(Text(spokenValue(of: gap)))
        .accessibilityAddTraits(round.selected == index ? .isSelected : [])
        .accessibilityIdentifier("story-gap-\(index + 1)")
    }

    private func spokenValue(of gap: StoryRound.Gap) -> AttributedString {
        guard let placed = gap.placed else { return AttributedString(String(localized: "games.story.empty", table: "Games")) }
        guard round.isChecked else { return .korean(placed) }
        let result = gap.isRight
            ? String(localized: "games.option.right", table: "Games") : String(localized: "games.option.wrong", table: "Games")
        return AttributedString(result + ". ") + .korean(gap.answer)
    }

    private func spoken(_ line: StoryRound.Line) -> AttributedString {
        if round.isChecked { return .korean(line.sentence) }
        var text = AttributedString()
        for token in line.tokens {
            if !text.characters.isEmpty { text += AttributedString(" ") }
            for part in token {
                switch part {
                case .text(let string): text += .korean(string)
                case .gap(let index):
                    if let placed = round.gaps[index].placed {
                        text += .korean(placed)
                    } else {
                        text += AttributedString(String(localized: "games.story.gap \(index + 1)", table: "Games") + " ")
                    }
                }
            }
        }
        return text
    }

    // MARK: - Words

    private var bank: some View {
        FlowLayout(spacing: 8, rowSpacing: 8, alignment: .center) {
            ForEach(round.bank, id: \.self) { word in
                // A used word keeps its place, so the others do not jump.
                if round.isUsed(word) { wordButton(word).hidden() } else { wordButton(word) }
            }
        }
    }

    private func wordButton(_ word: String) -> some View {
        let isRight = round.selected.map { round.gaps[$0].answer == word } ?? false
        return Button { onPlace(word) } label: { KoreanText(word, size: .reading, weight: .semibold) }
            .buttonStyle(StoryChipStyle(look: .word))
            .accessibilityIdentifier(gamesOptionIdentifier(isRight: isRight))
    }

    private var bottomBar: some View {
        VStack(spacing: 12) {
            if round.isChecked {
                Button(action: onNext) { Text("common.next") }.primaryButtonStyle()
            } else {
                if !typeSize.isAccessibilitySize { bank }
                Button(action: onCheck) { Text("common.check") }
                    .primaryButtonStyle()
                    .disabled(!round.isFull)
            }
        }
        .padding()
        .background(theme.background)
    }
}

/// A gap of the story or a word for it. Right and wrong gaps carry a symbol as well (never colour alone).
private struct StoryChipStyle: ButtonStyle {
    enum Look { case word, gap, selected, right, wrong }
    let look: Look
    @Environment(\.theme) private var theme
    @ScaledMetric(relativeTo: .title3) private var emptyWidth = 56

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let tint: Color? = switch look {
        case .word, .gap: nil
        case .selected: theme.tint
        case .right: theme.success
        case .wrong: theme.error
        }
        configuration.label
            .foregroundStyle(theme.text)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minWidth: look == .word ? 44 : emptyWidth, minHeight: 44)
            .background { if let tint { shape.fill(tint.opacity(0.14)) } }
            .background(shape.fill(theme.surface))
            .overlay {
                shape.strokeBorder(
                    tint ?? (look == .gap ? theme.secondaryText : theme.border),
                    style: StrokeStyle(lineWidth: tint == nil ? 1 : 2, dash: look == .gap ? [5, 4] : [])
                )
            }
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(shape)
    }
}

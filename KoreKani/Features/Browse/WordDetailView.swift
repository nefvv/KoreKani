import SwiftUI
import KoreanCore

/// The detail of one word (T6.7, R7.3–R7.5), pushed from `WordListView`.
struct WordDetailView: View {
    let itemID: String
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    @State private var newSynonym = ""
    @State private var note = ""
    @State private var noteLoaded = false
    @State private var confirmsRelearn = false
    @FocusState private var noteFocused: Bool

    var body: some View {
        if let item = model.item(for: itemID), let state = model.state(for: itemID) {
            content(item: item, state: state)
        } else {
            ContentUnavailableView {
                Label { Text("browse.unavailable", tableName: "Browse") } icon: { Image(systemName: "lock.fill") }
            }
        }
    }

    private func content(item: ContentItem, state: ItemState) -> some View {
        List {
            Section {
                WordCard(item: item, locale: model.content.locale)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }.themedRows()
            progressSection(state)
            if state.stage == 9 {
                Section {
                    Button { confirmsRelearn = true } label: { Text("browse.relearn", tableName: "Browse") }
                }.themedRows()
            }
            synonymsSection(state)
            noteSection(state)
        }
        .themedList()
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !noteLoaded else { return }
            note = state.userNote
            noteLoaded = true
        }
        .onDisappear(perform: saveNote)
        // Leaving the app while typing must not lose the note: the app may be ended in the background.
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { saveNote() }
        }
        .confirmationDialog(
            Text("browse.relearn.title", tableName: "Browse"),
            isPresented: $confirmsRelearn,
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                model.relearn(itemID: itemID)
            } label: { Text("browse.relearn.confirm", tableName: "Browse") }
        } message: {
            Text("browse.relearn.message", tableName: "Browse")
        }
    }

    private func progressSection(_ state: ItemState) -> some View {
        Section {
            LabeledContent {
                StageChip(stage: state.stage)
            } label: { Text("browse.stage", tableName: "Browse") }
            LabeledContent {
                if let next = state.nextReviewAt {
                    VStack(alignment: .trailing) {
                        Text(next.formatted(date: .abbreviated, time: .shortened)).themedSecondary()
                        if next <= model.now {
                            Text("browse.due", tableName: "Browse").font(.footnote).foregroundStyle(theme.secondaryText)
                        }
                    }
                } else {
                    Text("browse.nextReview.none", tableName: "Browse")
                }
            } label: { Text("browse.nextReview", tableName: "Browse") }
            LabeledContent {
                Text(state.correctResults, format: .number).themedSecondary()
            } label: { Label { Text("browse.correct", tableName: "Browse") } icon: { Image(systemName: "checkmark.circle") } }
            LabeledContent {
                Text(state.incorrectResults, format: .number).themedSecondary()
            } label: { Label { Text("browse.wrong", tableName: "Browse") } icon: { Image(systemName: "xmark.circle") } }
        }.themedRows()
    }

    private func synonymsSection(_ state: ItemState) -> some View {
        Section {
            ForEach(state.userSynonyms, id: \.self) { synonym in
                Text(synonym)
                    .swipeActions {
                        Button(role: .destructive) {
                            remove(synonym, from: state)
                        } label: { Label { Text("browse.synonyms.remove", tableName: "Browse") } icon: { Image(systemName: "trash") } }
                    }
                    .accessibilityAction(named: Text("browse.synonyms.remove", tableName: "Browse")) {
                        remove(synonym, from: state)
                    }
            }
            HStack {
                TextField(text: $newSynonym) { Text("browse.synonyms.add", tableName: "Browse") }
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { add(to: state) }
                    .submitLabel(.done)
                Button { add(to: state) } label: {
                    Image(systemName: "plus.circle.fill")
                        .accessibilityLabel(Text("browse.synonyms.addButton", tableName: "Browse"))
                }
                .disabled(BrowseSynonyms.adding(newSynonym, to: state.userSynonyms) == nil)
            }
        } header: {
            Text("browse.synonyms", tableName: "Browse").themedSecondary()
        } footer: {
            Text("browse.synonyms.footer", tableName: "Browse").themedSecondary()
        }.themedRows()
    }

    private func noteSection(_ state: ItemState) -> some View {
        Section {
            TextField(text: $note, axis: .vertical) { Text("browse.note.placeholder", tableName: "Browse") }
                .focused($noteFocused)
                .lineLimit(1...6)
                .onChange(of: noteFocused) { _, focused in
                    if !focused { saveNote() }
                }
        } header: {
            Text("browse.note", tableName: "Browse").themedSecondary()
        }.themedRows()
    }

    private func add(to state: ItemState) {
        guard let updated = BrowseSynonyms.adding(newSynonym, to: state.userSynonyms) else { return }
        model.updateSynonyms(itemID: itemID, updated)
        newSynonym = ""
    }

    private func remove(_ synonym: String, from state: ItemState) {
        model.updateSynonyms(itemID: itemID, state.userSynonyms.filter { $0 != synonym })
    }

    private func saveNote() {
        guard noteLoaded, let state = model.state(for: itemID), state.userNote != note else { return }
        model.updateNote(itemID: itemID, note)
    }
}

/// Adding a synonym: trimmed, not empty, not already there (compared normalized, R6.1), and
/// without Hangul (a Hangul answer to a Meaning question is a wrong-script retry, design §7.1,
/// so such a synonym could never match).
enum BrowseSynonyms {
    /// The new list, or nil when `text` adds nothing.
    static func adding(_ text: String, to synonyms: [String]) -> [String]? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = GermanNormalizer.normalize(trimmed)
        guard !key.isEmpty, !Hangul.containsHangul(trimmed), !synonyms.contains(where: { GermanNormalizer.normalize($0) == key }) else { return nil }
        return synonyms + [trimmed]
    }
}

#if DEBUG
private extension AppModel {
    /// Level 1's first item at `stage`, with counts, a synonym and a note.
    static func previewDetail(stage: Int) -> (AppModel, String) {
        var id = ""
        let model = AppModel.preview { store, content, now in
            let item = content.allItems[0]
            id = item.id
            store.overwrite([
                ItemState(
                    itemID: item.id, stage: stage, unlockedAt: now, startedAt: stage > 0 ? now : nil,
                    nextReviewAt: (1...8).contains(stage) ? now.addingTimeInterval(5 * 3600) : nil,
                    burnedAt: stage == 9 ? now : nil, correctResults: 6, incorrectResults: 2,
                    userSynonyms: ["Beispiel"], userNote: "Merkhilfe"
                )
            ], at: now)
        }
        return (model, id)
    }
}

#Preview("Stage 1") {
    let (model, id) = AppModel.previewDetail(stage: 1)
    return NavigationStack { WordDetailView(itemID: id) }.environment(model)
}

#Preview("Stage 5") {
    let (model, id) = AppModel.previewDetail(stage: 5)
    return NavigationStack { WordDetailView(itemID: id) }.environment(model)
}

#Preview("Stage 9") {
    let (model, id) = AppModel.previewDetail(stage: 9)
    return NavigationStack { WordDetailView(itemID: id) }.environment(model)
}
#endif

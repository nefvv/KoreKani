#if DEBUG
import SwiftUI
import KoreanCore

/// Every design-system component on one screen (T6.1). DEBUG only, used by the previews below,
/// so the section titles are not localized.
struct DesignGallery: View {
    var theme: AppTheme = .bluete

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                section("Kani") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 96))]) {
                        ForEach(MascotMood.allCases, id: \.self) { MascotView(mood: $0, size: 96) }
                    }
                    ThemeProgressBar(fraction: 0.4, height: 8, mascot: .idle)
                    ThemeProgressBar(fraction: 0.4)
                }
                section("Cherry tree") {
                    BlossomTreeView(blossoms: 60)
                }
                section("Stages") {
                    ForEach(Stage.allCases, id: \.self) { StageChip(stage: $0) }
                }
                section("Stage groups") {
                    ForEach(StageGroup.allCases, id: \.self) { StageGroupLabel(group: $0) }
                }
                section("Facets") {
                    HStack {
                        FacetBadge(facet: .meaning)
                        FacetBadge(facet: .recall)
                    }
                }
                section("Korean text") {
                    KoreanText("물", size: .hero)
                    KoreanText("감사합니다", size: .title)
                    KoreanText("우유", size: .headline)
                    KoreanText("안녕하세요", size: .body)
                }
                section("Word classes") {
                    ForEach(WordClass.allCases, id: \.self) { WordClassChip(wordClass: $0) }
                }
                section("Buttons") {
                    Button {} label: { Text("common.next") }.primaryButtonStyle()
                    Button {} label: { Text("common.back") }.secondaryButtonStyle()
                    HStack {
                        Button {} label: { Text("common.check") }
                        Button {} label: { Text("common.cancel") }
                        Button {} label: { Text("common.close") }
                        Button {} label: { Text("common.done") }
                        Button {} label: { Text("common.end") }
                    }
                }
                section("Card") {
                    Card {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("common.done").font(.headline)
                            StageChip(stage: 3)
                        }
                    }
                }
                section("Word card") {
                    if let item = try? ContentLoader.loadBundled(preferredLanguages: ["de"]).allItems.first {
                        WordCard(item: item, locale: "de", examplesExpanded: true)
                    }
                }
                section("Speak button") {
                    SpeakButton(text: "물")
                }
                section("Keyboard hint") {
                    KeyboardSwitchHint()
                }
            }
            .padding()
        }
        .themedScreen()
        .environment(\.theme, theme)
        .tint(theme.tint)
        .fontDesign(theme.latinDesign)
        .preferredColorScheme(theme.forcesDark ? .dark : nil)
        .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: title).font(.caption).foregroundStyle(.secondary).textCase(.uppercase)
            content()
        }
    }
}

#Preview("Kirschblüte light") {
    DesignGallery(theme: .bluete).preferredColorScheme(.light)
}

#Preview("Kirschblüte dark") {
    DesignGallery(theme: .bluete).preferredColorScheme(.dark)
}

#Preview("Seoul") {
    DesignGallery(theme: .seoul)
}

#Preview("Jeju") {
    DesignGallery(theme: .jeju)
}

#Preview("Busan") {
    DesignGallery(theme: .busan)
}

#Preview("Garten light") {
    DesignGallery(theme: .garten).preferredColorScheme(.light)
}

#Preview("Garten dark") {
    DesignGallery(theme: .garten).preferredColorScheme(.dark)
}

#Preview("Seoul bei Nacht") {
    DesignGallery(theme: .nacht)
}

#Preview("Pop") {
    DesignGallery(theme: .pop)
}

#Preview("Dynamic Type accessibility 3") {
    DesignGallery(theme: .hanji).dynamicTypeSize(.accessibility3)
}
#endif

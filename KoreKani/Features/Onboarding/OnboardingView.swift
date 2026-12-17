import SwiftUI
import KoreanCore

/// First-launch onboarding (T6.9, R1), shown by `RootView` while `settings.onboardingDone` is
/// false: three pages in a paged `TabView`. "Überspringen" applies the defaults; the reminder
/// toggle asks for notification permission only when switched on (R1.5).
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.startSession) private var startSession
    @State private var flow: OnboardingFlow

    /// `startPage` exists for previews; `OnboardingView()` starts on the first page.
    init(startPage: Int = 0) {
        _flow = State(initialValue: OnboardingFlow(page: startPage))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button { Task { await flow.skip(model: model) } } label: {
                    Text("onboarding.skip", tableName: "Onboarding")
                }
                .padding()
            }
            TabView(selection: $flow.page) {
                OnboardingWelcomePage().tag(0)
                OnboardingHowPage().tag(1)
                OnboardingSetupPage().tag(2)
            }
            .tabViewStyle(.page)
            // The page dots are white by default and vanish on the light grouped background.
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            primaryButton
                .padding(.horizontal)
                .padding(.bottom)
        }
        .themedScreen()
    }

    @ViewBuilder private var primaryButton: some View {
        if flow.isLastPage {
            VStack(spacing: 8) {
                Button { flow.finish(model: model) } label: {
                    Text("onboarding.start", tableName: "Onboarding")
                }
                .primaryButtonStyle()
                // R14.1: a quiet secondary action, so beginners take the main path.
                Button {
                    flow.finish(model: model)
                    startSession(.placement)
                } label: {
                    Text("onboarding.placement", tableName: "Onboarding")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderless)
                .controlSize(.large)
            }
        } else {
            Button {
                withAnimation(reduceMotion ? nil : .default) { flow.next() }
            } label: { Text("common.next") }
                .primaryButtonStyle()
        }
    }
}

private struct OnboardingWelcomePage: View {
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image(systemName: "character.book.closed.fill")
                    .font(.system(size: 80))
                    .foregroundStyle(theme.stageColor(.tree))
                    .accessibilityHidden(true)
                Text("onboarding.welcome.title", tableName: "Onboarding")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("onboarding.welcome.subtitle", tableName: "Onboarding")
                    .font(.title3)
                    .foregroundStyle(theme.secondaryText)
            }
            .multilineTextAlignment(.center)
            .padding()
        }
    }
}

private struct OnboardingHowPage: View {
    @Environment(\.theme) private var theme
    /// Grows with Dynamic Type so the `.title` symbols never spill into the text.
    @ScaledMetric(relativeTo: .title) private var symbolWidth = 44.0

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Text("onboarding.how.title", tableName: "Onboarding")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                step("books.vertical.fill", theme.stageColor(.seedling)) {
                    Text("onboarding.how.levels", tableName: "Onboarding")
                }
                Image(systemName: "arrow.down").foregroundStyle(theme.secondaryText).accessibilityHidden(true)
                step("leaf.fill", theme.stageColor(.plant)) {
                    Text("onboarding.how.lessons", tableName: "Onboarding")
                }
                Image(systemName: "arrow.down").foregroundStyle(theme.secondaryText).accessibilityHidden(true)
                step("tree.fill", theme.stageColor(.tree)) {
                    Text("onboarding.how.reviews", tableName: "Onboarding")
                }
            }
            .padding()
        }
    }

    private func step(_ symbol: String, _ color: Color, @ViewBuilder text: () -> some View) -> some View {
        HStack(spacing: 16) {
            Image(systemName: symbol)
                .font(.title)
                .foregroundStyle(color)
                .frame(width: symbolWidth)
                .accessibilityHidden(true)
            text().frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct OnboardingSetupPage: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var settings = model.settings
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("onboarding.setup.title", tableName: "Onboarding")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 12) {
                    Text("onboarding.setup.batch", tableName: "Onboarding").font(.headline)
                    Picker(selection: $settings.lessonBatchSize) {
                        ForEach(AppSettings.lessonBatchSizeOptions, id: \.self) { Text($0, format: .number).tag($0) }
                    } label: {
                        Text("onboarding.setup.batch", tableName: "Onboarding")
                    }
                    .pickerStyle(.segmented)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Toggle(isOn: reminders) {
                        Text("onboarding.setup.reminders", tableName: "Onboarding")
                    }
                    Text("onboarding.setup.remindersHint", tableName: "Onboarding")
                        .font(.footnote)
                        .foregroundStyle(theme.secondaryText)
                }
            }
            .padding()
        }
    }

    private var reminders: Binding<Bool> {
        Binding(
            get: { model.settings.remindersEnabled },
            set: { value in
                // Shown at once so the switch does not flick back until the task runs;
                // `setRemindersEnabled` sets the same value first, then asks (R1.5).
                model.settings.remindersEnabled = value
                Task { await model.setRemindersEnabled(value) }
            }
        )
    }
}

#if DEBUG
#Preview("Willkommen, hell") {
    OnboardingView().environment(AppModel.preview()).preferredColorScheme(.light)
}
#Preview("Willkommen, dunkel, groß") {
    OnboardingView().environment(AppModel.preview())
        .preferredColorScheme(.dark).dynamicTypeSize(.accessibility3)
}
#Preview("Ablauf, hell") {
    OnboardingView(startPage: 1).environment(AppModel.preview()).preferredColorScheme(.light)
}
#Preview("Ablauf, dunkel, groß") {
    OnboardingView(startPage: 1).environment(AppModel.preview())
        .preferredColorScheme(.dark).dynamicTypeSize(.accessibility3)
}
#Preview("Start, hell") {
    OnboardingView(startPage: 2).environment(AppModel.preview()).preferredColorScheme(.light)
}
#Preview("Start, dunkel, groß") {
    OnboardingView(startPage: 2).environment(AppModel.preview())
        .preferredColorScheme(.dark).dynamicTypeSize(.accessibility3)
}
#endif

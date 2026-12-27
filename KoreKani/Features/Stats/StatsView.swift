import SwiftUI
import KoreanCore

/// "Fortschritt" (R24.2, R26.2): the streak with its last week, the daily activity, the growth of the
/// finished and harvested words, and the difficult words. Pushed from Home.
struct StatsView: View {
    @Environment(AppModel.self) private var model
    /// Read once when the screen appears: the history is every log ever written.
    @State private var history: ProgressHistory?

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                StatsStreakCard(streak: model.streak)
                if let history {
                    StatsActivityCard(days: history.last(StatsRange.activityDays))
                    StatsGrowthCard(history: history)
                }
                StatsDifficultCard()
            }
            .padding()
        }
        .themedScreen()
        .navigationTitle(Text("stats.title", tableName: "Stats"))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("stats-screen")
        .onAppear { history = model.progressHistory() }
    }
}

#if DEBUG
/// The seeded test profiles as preview learners.
@MainActor private func statsPreview(_ profile: TestProfile) -> some View {
    let model = try? TestProfileLaunch.makeModel(profile, clock: FixedClock(AppModel.previewDate))
    model?.start()
    return NavigationStack { StatsView() }.appEnvironment(model ?? AppModel.firstLaunch)
}

#Preview("New learner") {
    NavigationStack { StatsView() }.appEnvironment(AppModel.firstLaunch)
}

#Preview("Steady learner") {
    statsPreview(.steady)
}

#Preview("Many words, dark") {
    statsPreview(.level50).preferredColorScheme(.dark)
}
#endif

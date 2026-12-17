import SwiftUI
import KoreanCore

/// The Start tab (T6.2). Shown inside `RootView`'s `NavigationStack`.
///
/// Home owns no presentation state: sessions start through `\.startSession`. Times are formatted
/// absolutely from `AppModel`'s time (never the system clock, R12.2).
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.startSession) private var startSession

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                levelCard
                if LearningLockHomeCard.isVisible(model.lockGate) {
                    LearningLockHomeCard()
                }
                primaryCard
                if model.showsPractice {
                    HomePracticeCard()
                }
                if model.showsSecondaryLessons {
                    Button { startSession(.lessons) } label: {
                        Text("home.lessons.title", tableName: "Home")
                    }
                    .secondaryButtonStyle()
                }
                if let hint = model.homeHint {
                    Label {
                        switch hint {
                        case .backlog(let count): Text("home.backlog \(count)", tableName: "Home")
                        case .overload: Text("home.overload", tableName: "Home")
                        }
                    } icon: {
                        Image(systemName: "lightbulb")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                }
                if !model.isOnVacation {
                    forecastCard
                }
                stageCard
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("tab.home")
    }

    // MARK: Level

    @ViewBuilder private var levelCard: some View {
        if let level = model.currentLevel, let progress = model.currentLevelProgress {
            let summary = HomeSummary(progress: progress, forecast: model.forecast)
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label {
                            Text("home.level \(level)", tableName: "Home").font(.headline)
                        } icon: {
                            Image(systemName: "star.circle.fill").foregroundStyle(.tint)
                        }
                        Spacer()
                        Text(model.content.level(number: level)?.title(for: model.content.locale) ?? "")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    ProgressView(value: summary.progressFraction)
                    Text("home.progress \(summary.knownCount) \(summary.threshold)", tableName: "Home")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: Primary card (R2.1)

    @ViewBuilder private var primaryCard: some View {
        switch model.homeAction {
        case .reviews(let count):
            Card {
                VStack(spacing: 12) {
                    Text("home.reviews.count \(count)", tableName: "Home").font(.title3.weight(.semibold))
                    Button { startSession(.reviews) } label: {
                        Text("home.reviews.title", tableName: "Home")
                    }
                    .primaryButtonStyle()
                }
                .frame(maxWidth: .infinity)
            }
        case .lessons(let count):
            Card {
                VStack(spacing: 12) {
                    Text("home.lessons.count \(count)", tableName: "Home").font(.title3.weight(.semibold))
                    Button { startSession(.lessons) } label: {
                        Text("home.lessons.title", tableName: "Home")
                    }
                    .primaryButtonStyle()
                }
                .frame(maxWidth: .infinity)
            }
        case .waiting(let next):
            Card {
                VStack(alignment: .leading, spacing: 4) {
                    Text("home.done.title", tableName: "Home").font(.title3.weight(.semibold))
                    nextReviewText(next).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        case .allLearned:
            Card {
                Text("home.allLearned", tableName: "Home").font(.title3.weight(.semibold))
            }
        case .vacation(let since):
            HomeVacationCard(since: since)
        }
    }

    /// "Nächste Wiederholung um 14:00", with "morgen" or the date when it is not today.
    private func nextReviewText(_ next: Date) -> Text {
        let time = next.formatted(date: .omitted, time: .shortened)
        switch HomeNextReviewDay(next: next, now: model.now) {
        case .today:
            return Text("home.done.next \(time)", tableName: "Home")
        case .tomorrow:
            return Text("home.done.next.tomorrow \(time)", tableName: "Home")
        case .later:
            let day = next.formatted(.dateTime.weekday(.wide).day().month(.wide))
            return Text("home.done.next.date \(day) \(time)", tableName: "Home")
        }
    }

    // MARK: Forecast and stages

    private var forecastCard: some View {
        let forecast = model.forecast
        let summary = HomeSummary(progress: nil, forecast: forecast)
        let note = HomeForecastNote(dueNow: forecast.dueNow, scheduledIn24h: summary.scheduledIn24h)
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("home.forecast.title", tableName: "Home").font(.headline)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityValue(
                        note == .chart
                            ? Text("home.forecast.total \(summary.forecastTotal)", tableName: "Home") : Text(verbatim: "")
                    )
                switch note {
                case .chart:
                    HomeForecastChart(forecast: forecast)
                case .dueNowOnly(let count):
                    // Already due reviews are in the primary card; say "no further" so this doesn't contradict it.
                    Text("home.forecast.duenow \(count)", tableName: "Home").foregroundStyle(.secondary)
                case .empty:
                    Text("home.forecast.empty", tableName: "Home").foregroundStyle(.secondary)
                }
            }
        }
    }

    private var stageCard: some View {
        HomeStageCard(groupCounts: model.stageGroupCounts, stageCounts: HomeSummary.stageCounts(in: model.states))
    }
}

#if DEBUG
#Preview("First launch") {
    NavigationStack { HomeView() }.environment(AppModel.firstLaunch)
}

#Preview("Reviews and lessons") {
    NavigationStack { HomeView() }.environment(AppModel.reviewsAndLessons)
}

#Preview("Only lessons, dark") {
    NavigationStack { HomeView() }.environment(AppModel.onlyLessons).preferredColorScheme(.dark)
}

#Preview("Nothing due") {
    NavigationStack { HomeView() }.environment(AppModel.nothingDue)
}

#Preview("Everything learned, dark") {
    NavigationStack { HomeView() }.environment(AppModel.everythingLearned).preferredColorScheme(.dark)
}

#Preview("Vacation") {
    NavigationStack { HomeView() }.environment(AppModel.onVacation)
}

#Preview("Vacation, dark") {
    NavigationStack { HomeView() }.environment(AppModel.onVacation).preferredColorScheme(.dark)
}

#Preview("Lern-Sperre") {
    NavigationStack { HomeView() }.environment(AppModel.lockOn)
}

#Preview("Lern-Sperre, goal met, dark") {
    NavigationStack { HomeView() }.environment(AppModel.lockGoalMet).preferredColorScheme(.dark)
}

#Preview("Overload hint") {
    NavigationStack { HomeView() }.environment(AppModel.overload)
}

#Preview("Big pile hint") {
    NavigationStack { HomeView() }.environment(AppModel.backlog)
}
#endif

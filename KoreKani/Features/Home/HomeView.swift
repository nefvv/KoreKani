import SwiftUI
import KoreanCore

/// The Start tab (T6.2). Shown inside `RootView`'s `NavigationStack`.
///
/// Home owns no presentation state: sessions start through `\.startSession`. Times are formatted
/// absolutely from `AppModel`'s time (never the system clock, R12.2).
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.startSession) private var startSession
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                levelCard
                if LearningLockHomeCard.isVisible(model.lockGate) {
                    LearningLockHomeCard()
                }
                primaryCard
                HomeProgressCard()
                if model.showsPractice {
                    HomePracticeCard()
                }
                if model.showsSecondaryLessons {
                    lessonsRow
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
                    .foregroundStyle(theme.secondaryText)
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
        .themedScreen()
        .navigationTitle("tab.home")
    }

    // MARK: Level

    @ViewBuilder private var levelCard: some View {
        if let level = model.currentLevel, let progress = model.currentLevelProgress {
            let summary = HomeSummary(progress: progress, forecast: model.forecast)
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    // At accessibility sizes the level and its title stack instead of wrapping letter by letter.
                    let levelLabel = Label {
                        Text("home.level \(level)", tableName: "Home").font(.headline)
                    } icon: {
                        Image(systemName: "star.circle.fill").foregroundStyle(theme.tint)
                    }
                    let levelTitle = Text(model.content.level(number: level)?.title(for: model.content.locale) ?? "")
                        .font(.subheadline).foregroundStyle(theme.secondaryText)
                    if typeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 4) { levelLabel; levelTitle }
                    } else {
                        HStack {
                            levelLabel
                            Spacer()
                            levelTitle
                        }
                    }
                    ThemeProgressBar(fraction: summary.progressFraction)
                    Text("home.progress \(summary.knownCount) \(summary.threshold)", tableName: "Home")
                        .font(.subheadline).foregroundStyle(theme.secondaryText)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: Primary card (R2.1)

    @ViewBuilder private var primaryCard: some View {
        switch model.homeAction {
        case .reviews(let count):
            HomeDueCard {
                VStack(alignment: .leading, spacing: 16) {
                    dueHeadline(Text("home.reviews.count \(count)", tableName: "Home"), mood: .happy)
                    Button { startSession(.reviews) } label: {
                        Text("home.reviews.title", tableName: "Home")
                    }
                    .buttonStyle(HomeOnAccentButtonStyle())
                }
            }
        case .lessons(let count):
            HomeDueCard {
                VStack(alignment: .leading, spacing: 16) {
                    dueHeadline(Text("home.lessons.count \(count)", tableName: "Home"), mood: .idle)
                    Button { startSession(.lessons) } label: {
                        Text("home.lessons.title", tableName: "Home")
                    }
                    .buttonStyle(HomeOnAccentButtonStyle())
                }
            }
        case .waiting(let next):
            Card {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("home.done.title", tableName: "Home").font(.title3.weight(.semibold))
                        nextReviewText(next).foregroundStyle(theme.secondaryText)
                    }
                    .accessibilityElement(children: .combine)
                    Spacer(minLength: 0)
                    mascot(.sleeping)
                }
            }
        case .allLearned:
            Card {
                HStack(spacing: 12) {
                    Text("home.allLearned", tableName: "Home").font(.title3.weight(.semibold))
                    Spacer(minLength: 0)
                    mascot(.happy)
                }
            }
        case .vacation(let since):
            HomeVacationCard(since: since)
        }
    }

    /// The number on the accent card, with Kani standing on the button below it.
    private func dueHeadline(_ count: Text, mood: MascotMood) -> some View {
        HStack(spacing: 8) {
            count
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(theme.onAccent)
            Spacer(minLength: 0)
            mascot(mood)
                // The gap to the button (16) and the empty strip below Kani's feet.
                .padding(.bottom, -16 - Self.mascotSize * KaniArtwork.footMargin)
        }
        .zIndex(1)
    }

    private static let mascotSize: CGFloat = 76

    /// Kani beside the main message (R30.2); at accessibility sizes the text needs the room.
    @ViewBuilder private func mascot(_ mood: MascotMood) -> some View {
        if !typeSize.isAccessibilitySize {
            MascotView(mood: mood, size: Self.mascotSize)
        }
    }

    /// "Neue Wörter lernen" next to reviews: a row with a round icon (Home mockup).
    private var lessonsRow: some View {
        Button { startSession(.lessons) } label: {
            Card {
                HStack(spacing: 14) {
                    Image(systemName: "leaf.fill")
                        .font(.title3)
                        .foregroundStyle(theme.onHighlight)
                        .frame(width: 44, height: 44)
                        .background(theme.highlight, in: Circle())
                        .accessibilityHidden(true)
                    Text("home.lessons.title", tableName: "Home")
                        .font(.headline)
                        .foregroundStyle(theme.text)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(theme.secondaryText)
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.plain)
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
                    Text("home.forecast.duenow \(count)", tableName: "Home").foregroundStyle(theme.secondaryText)
                case .empty:
                    Text("home.forecast.empty", tableName: "Home").foregroundStyle(theme.secondaryText)
                }
            }
        }
    }

    private var stageCard: some View {
        HomeStageCard(groupCounts: model.stageGroupCounts, stageCounts: HomeSummary.stageCounts(in: model.states))
    }
}


/// The accent-filled "due" card (Home mockup): the design's card shape, border and shadow with
/// the accent as fill. Text inside uses `onAccent`.
private struct HomeDueCard<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.theme) private var theme

    var body: some View {
        let style = theme.cardStyle
        let shape = RoundedRectangle(cornerRadius: style.cornerRadius, style: .continuous)
        content
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    switch style.shadow {
                    case .none: EmptyView()
                    case .glow: shape.fill(theme.accent).blur(radius: 14).opacity(0.35)
                    case .hardOffset(let offset): shape.fill(theme.border).offset(x: offset, y: offset)
                    }
                    shape.fill(theme.accent)
                }
            }
            .overlay {
                if style.borderWidth > 0 { shape.strokeBorder(theme.border, lineWidth: style.borderWidth) }
            }
    }
}

/// Button on the accent card: `onAccent` fill, accent label (the reverse of the primary button).
private struct HomeOnAccentButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HomeOnAccentButtonBody(configuration: configuration)
    }
}

private struct HomeOnAccentButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.theme) private var theme

    var body: some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(theme.accent)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background {
                if case .capsule = theme.buttonLook.shape {
                    Capsule().fill(theme.onAccent)
                } else if case .rounded(let radius) = theme.buttonLook.shape {
                    RoundedRectangle(cornerRadius: radius, style: .continuous).fill(theme.onAccent)
                }
            }
            .opacity(configuration.isPressed ? 0.85 : 1)
            .contentShape(Rectangle())
    }
}

#if DEBUG
#Preview("First launch") {
    NavigationStack { HomeView() }.appEnvironment(AppModel.firstLaunch)
}

#Preview("Reviews and lessons") {
    NavigationStack { HomeView() }.appEnvironment(AppModel.reviewsAndLessons)
}

#Preview("Only lessons, dark") {
    NavigationStack { HomeView() }.appEnvironment(AppModel.onlyLessons).preferredColorScheme(.dark)
}

#Preview("Reviews and lessons, Seoul") {
    NavigationStack { HomeView().environment(\.theme, .seoul) }.appEnvironment(AppModel.reviewsAndLessons)
}

#Preview("Reviews and lessons, Pop") {
    NavigationStack { HomeView().environment(\.theme, .pop) }.appEnvironment(AppModel.reviewsAndLessons)
}

#Preview("Reviews and lessons, Seoul bei Nacht") {
    NavigationStack { HomeView().environment(\.theme, .nacht) }.appEnvironment(AppModel.reviewsAndLessons)
}

#Preview("Reviews and lessons, dark") {
    NavigationStack { HomeView() }.appEnvironment(AppModel.reviewsAndLessons).preferredColorScheme(.dark)
}

#Preview("Nothing due") {
    NavigationStack { HomeView() }.appEnvironment(AppModel.nothingDue)
}

#Preview("Everything learned, dark") {
    NavigationStack { HomeView() }.appEnvironment(AppModel.everythingLearned).preferredColorScheme(.dark)
}

#Preview("Vacation") {
    NavigationStack { HomeView() }.appEnvironment(AppModel.onVacation)
}

#Preview("Vacation, dark") {
    NavigationStack { HomeView() }.appEnvironment(AppModel.onVacation).preferredColorScheme(.dark)
}

#Preview("Lern-Sperre") {
    NavigationStack { HomeView() }.appEnvironment(AppModel.lockOn)
}

#Preview("Lern-Sperre, goal met, dark") {
    NavigationStack { HomeView() }.appEnvironment(AppModel.lockGoalMet).preferredColorScheme(.dark)
}

#Preview("Overload hint") {
    NavigationStack { HomeView() }.appEnvironment(AppModel.overload)
}

#Preview("Big pile hint") {
    NavigationStack { HomeView() }.appEnvironment(AppModel.backlog)
}
#endif

import SwiftUI
import KoreanCore

/// Streak, freezes and finished words on Home (R23.5, R24.1); leads to "Fortschritt". A plain
/// card, so it stays quieter than the primary card (R2.1).
struct HomeProgressCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme

    var body: some View {
        let streak = model.streak
        NavigationLink {
            StatsView()
        } label: {
            Card {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        streakLine(streak)
                        freezes(streak)
                        if streak.days > 0, !streak.isActiveToday, !model.isOnVacation {
                            Text("home.streak.open", tableName: "Home")
                                .font(.subheadline)
                        }
                        Text("home.words \(model.finishedWordCount) \(model.totalWordCount) \(model.harvestedWordCount)", tableName: "Home")
                            .font(.subheadline)
                            .foregroundStyle(theme.secondaryText)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(theme.secondaryText)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(theme.text)
                .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("progress-card")
    }

    private func streakLine(_ streak: LearningStreak) -> some View {
        Label {
            if streak.days > 0 {
                Text("home.streak.days \(streak.days)", tableName: "Home")
            } else {
                Text("home.streak.new", tableName: "Home")
            }
        } icon: {
            Image(systemName: "flame.fill").foregroundStyle(theme.tint)
        }
        .font(.headline)
    }

    private func freezes(_ streak: LearningStreak) -> some View {
        HStack(spacing: 6) {
            ForEach(0..<LearningStreak.maxFreezes, id: \.self) { index in
                Image(systemName: "snowflake")
                    .foregroundStyle(index < streak.freezes ? theme.tint : theme.secondaryText)
                    .opacity(index < streak.freezes ? 1 : 0.35)
            }
            .accessibilityHidden(true)
            Text("home.streak.freezes \(streak.freezes) \(LearningStreak.maxFreezes)", tableName: "Home")
                .foregroundStyle(theme.secondaryText)
        }
        .font(.subheadline)
    }
}

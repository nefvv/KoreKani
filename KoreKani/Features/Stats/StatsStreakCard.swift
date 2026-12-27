import SwiftUI
import KoreanCore

/// The streak, the freezes and the last 7 days (R23, R24.2). Every state has its own icon.
struct StatsStreakCard: View {
    let streak: LearningStreak
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("stats.streak.title", tableName: "Stats").font(.headline)
                    .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 4) {
                    Label {
                        if streak.days > 0 {
                            Text("stats.streak.days \(streak.days)", tableName: "Stats")
                        } else {
                            Text("stats.streak.new", tableName: "Stats")
                        }
                    } icon: {
                        Image(systemName: "flame.fill").foregroundStyle(theme.tint)
                    }
                    .font(streak.days > 0 ? .title2.weight(.bold) : .body)
                    Label {
                        Text("stats.streak.freezes \(streak.freezes) \(LearningStreak.maxFreezes)", tableName: "Stats")
                    } icon: {
                        Image(systemName: "snowflake").foregroundStyle(theme.tint)
                    }
                    if let days = streak.daysUntilRefill {
                        Text("stats.streak.refill \(days)", tableName: "Stats")
                            .foregroundStyle(theme.secondaryText)
                    }
                }
                .font(.subheadline)
                .accessibilityElement(children: .combine)
                week
            }
        }
    }

    /// Seven columns; a list at accessibility text sizes, where columns would not fit.
    @ViewBuilder private var week: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(streak.week) { day in
                    HStack {
                        icon(day.status)
                        Text(day.date, format: .dateTime.weekday(.wide))
                        Spacer()
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(label(day))
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 0) {
                    ForEach(streak.week) { day in
                        VStack(spacing: 6) {
                            icon(day.status).frame(height: 24)
                            Text(day.date, format: .dateTime.weekday(.abbreviated))
                                .font(.caption)
                                .foregroundStyle(theme.secondaryText)
                        }
                        .frame(maxWidth: .infinity)
                        // Without a shape the audit measures only the small glyphs ("Hit area is too small").
                        .contentShape(Rectangle())
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(label(day))
                    }
                }
                legend
            }
        }
    }

    /// What the icons of this week mean.
    private var legend: some View {
        let order: [LearningStreak.DayStatus] = [.active, .frozen, .missed, .paused, .open]
        let present = order.filter { status in streak.week.contains { $0.status == status } }
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), alignment: .leading)], alignment: .leading, spacing: 4) {
            ForEach(present, id: \.self) { status in
                HStack(spacing: 4) {
                    icon(status)
                    Text(name(status))
                }
                .font(.caption)
                .foregroundStyle(theme.secondaryText)
            }
        }
        .accessibilityHidden(true)
    }

    private func icon(_ status: LearningStreak.DayStatus) -> some View {
        let symbol = switch status {
        case .active: "flame.fill"
        case .frozen: "snowflake"
        case .missed: "minus"
        case .paused: "pause.fill"
        case .open: "circle.dashed"
        }
        let color = switch status {
        case .active, .frozen: theme.tint
        case .missed, .paused, .open: theme.secondaryText
        }
        return Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
    }

    private func name(_ status: LearningStreak.DayStatus) -> LocalizedStringResource {
        switch status {
        case .active: LocalizedStringResource("stats.week.active", table: "Stats")
        case .frozen: LocalizedStringResource("stats.week.frozen", table: "Stats")
        case .missed: LocalizedStringResource("stats.week.missed", table: "Stats")
        case .paused: LocalizedStringResource("stats.week.paused", table: "Stats")
        case .open: LocalizedStringResource("stats.week.open", table: "Stats")
        }
    }

    private func label(_ day: LearningStreak.Day) -> Text {
        Text(verbatim: day.date.formatted(.dateTime.weekday(.wide)) + ": " + String(localized: name(day.status)))
    }
}

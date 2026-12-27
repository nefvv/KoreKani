import SwiftUI
import Charts
import KoreanCore

/// Reviews and new words per day. Reviews are bars, new words are diamonds on the same axis, so
/// the two differ in shape and not only in colour.
struct StatsActivityCard: View {
    let days: [ProgressHistory.Day]
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption2) private var height: CGFloat = 180
    @State private var selection: Date?

    var body: some View {
        let reviews = days.reduce(0) { $0 + $1.reviews }
        let lessons = days.reduce(0) { $0 + $1.lessons }
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("stats.activity.title", tableName: "Stats").font(.headline)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityValue(Text(verbatim: summary(reviews: reviews, lessons: lessons)))
                if reviews + lessons == 0 {
                    Text("stats.activity.empty", tableName: "Stats").foregroundStyle(theme.secondaryText)
                } else {
                    legend
                    readout
                    chart
                }
            }
        }
    }

    private var legend: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 16))
        return layout {
            Label {
                Text("stats.activity.reviews", tableName: "Stats")
            } icon: {
                Image(systemName: "rectangle.portrait.fill").foregroundStyle(theme.accent)
            }
            Label {
                Text("stats.activity.lessons", tableName: "Stats")
            } icon: {
                Image(systemName: "diamond.fill").foregroundStyle(theme.text)
            }
        }
        .font(.caption)
        .foregroundStyle(theme.secondaryText)
    }

    /// The touched day, else the totals of the range.
    private var readout: some View {
        let day = selection.flatMap { date in days.last { $0.date <= date } }
        let reviews = day?.reviews ?? days.reduce(0) { $0 + $1.reviews }
        let lessons = day?.lessons ?? days.reduce(0) { $0 + $1.lessons }
        let prefix = day.map { $0.date.formatted(.dateTime.day().month()) + ": " } ?? ""
        return Text(verbatim: prefix + summary(reviews: reviews, lessons: lessons))
            .font(.subheadline)
            .accessibilityHidden(true)
    }

    /// All 30 days, also those without a mark at either end.
    private var domain: ClosedRange<Date> {
        let first = days.first?.date ?? .distantPast
        let last = days.last?.date ?? first
        return first...(model.calendar.date(byAdding: .day, value: 1, to: last) ?? last)
    }

    private var chart: some View {
        Chart(days) { day in
            // No bar of height 0: it would be a VoiceOver element without a size.
            if day.reviews > 0 {
                BarMark(
                    x: .value(LocalizedStringResource("stats.axis.day", table: "Stats"), day.date, unit: .day),
                    y: .value(LocalizedStringResource("stats.activity.reviews", table: "Stats"), day.reviews)
                )
                .foregroundStyle(theme.accent)
                .cornerRadius(3)
                .accessibilityLabel(Text(day.date, format: .dateTime.day().month()))
                .accessibilityValue(Text(verbatim: summary(reviews: day.reviews, lessons: day.lessons)))
            }
            if day.lessons > 0 {
                // A halo in the card colour keeps the diamond visible on top of a dark bar.
                lessonMark(day, size: 130, color: theme.surface)
                    .accessibilityHidden(true)
                lessonMark(day, size: 45, color: theme.text)
                    .accessibilityLabel(Text(day.date, format: .dateTime.day().month()))
                    .accessibilityValue(Text(verbatim: summary(reviews: day.reviews, lessons: day.lessons)))
                    // The bar already says both numbers; without one the diamond does.
                    .accessibilityHidden(day.reviews > 0)
            }
        }
        .chartXScale(domain: domain)
        .chartXSelection(value: $selection)
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                AxisGridLine().foregroundStyle(theme.border.opacity(0.4))
                AxisValueLabel(format: .dateTime.day().month(.defaultDigits)).foregroundStyle(theme.secondaryText)
            }
        }
        .chartYAxis {
            AxisMarks { _ in
                AxisGridLine().foregroundStyle(theme.border.opacity(0.4))
                AxisValueLabel().foregroundStyle(theme.secondaryText)
            }
        }
        .frame(height: height)
    }

    private func lessonMark(_ day: ProgressHistory.Day, size: CGFloat, color: Color) -> some ChartContent {
        PointMark(
            x: .value(LocalizedStringResource("stats.axis.day", table: "Stats"), day.date, unit: .day),
            y: .value(LocalizedStringResource("stats.activity.lessons", table: "Stats"), day.lessons)
        )
        .symbol(.diamond)
        .symbolSize(size)
        .foregroundStyle(color)
    }

    private func summary(reviews: Int, lessons: Int) -> String {
        String(localized: "stats.count.reviews \(reviews)", table: "Stats") + ", "
            + String(localized: "stats.count.lessons \(lessons)", table: "Stats")
    }
}

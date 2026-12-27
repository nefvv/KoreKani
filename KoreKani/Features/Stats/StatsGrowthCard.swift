import SwiftUI
import Charts
import KoreanCore

/// Finished and harvested words over time. The lines differ by dash pattern as well as colour.
struct StatsGrowthCard: View {
    let history: ProgressHistory
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption2) private var height: CGFloat = 200
    @State private var range = StatsRange.month
    @State private var selection: Date?

    private var days: [ProgressHistory.Day] {
        range.dayCount.map(history.last) ?? history.days
    }

    var body: some View {
        let days = days
        let isEmpty = history.days.allSatisfy { $0.finished == 0 && $0.harvested == 0 }
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("stats.growth.title", tableName: "Stats").font(.headline)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityValue(Text(verbatim: isEmpty ? "" : summary(days.last)))
                if isEmpty {
                    Text("stats.growth.empty", tableName: "Stats").foregroundStyle(theme.secondaryText)
                } else {
                    Picker(selection: $range) {
                        ForEach(StatsRange.allCases) { Text($0.title).tag($0) }
                    } label: {
                        Text("stats.growth.range", tableName: "Stats")
                    }
                    .pickerStyle(.segmented)
                    legend
                    readout(days)
                    chart(days)
                }
            }
        }
    }

    private var legend: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 16))
        return layout {
            legendEntry(Text("stats.growth.finished", tableName: "Stats"), color: finishedColor, dash: [])
            legendEntry(Text("stats.growth.harvested", tableName: "Stats"), color: harvestedColor, dash: Self.harvestedDash)
        }
        .font(.caption)
        .foregroundStyle(theme.secondaryText)
    }

    private func legendEntry(_ text: Text, color: Color, dash: [CGFloat]) -> some View {
        HStack(spacing: 6) {
            Path { path in
                path.move(to: CGPoint(x: 0, y: 1.5))
                path.addLine(to: CGPoint(x: 22, y: 1.5))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 3, dash: dash))
            .frame(width: 22, height: 3)
            .accessibilityHidden(true)
            text
        }
    }

    private static let harvestedDash: [CGFloat] = [5, 3]
    private var finishedColor: Color { theme.stageColor(.plant) }
    private var harvestedColor: Color { theme.stageColor(.harvested) }

    /// The touched day, else today.
    private func readout(_ days: [ProgressHistory.Day]) -> some View {
        let touched = selection.flatMap { date in days.last { $0.date <= date } }
        let prefix = touched.map { $0.date.formatted(.dateTime.day().month().year()) + ": " } ?? ""
        return Text(verbatim: prefix + summary(touched ?? days.last))
            .font(.subheadline)
            .accessibilityHidden(true)
    }

    private func chart(_ days: [ProgressHistory.Day]) -> some View {
        Chart(days) { day in
            line(day, day.finished, series: LocalizedStringResource("stats.growth.finished", table: "Stats"), color: finishedColor, dash: [])
                .accessibilityLabel(Text(day.date, format: .dateTime.day().month()))
                .accessibilityValue(Text(verbatim: summary(day)))
            line(day, day.harvested, series: LocalizedStringResource("stats.growth.harvested", table: "Stats"), color: harvestedColor, dash: Self.harvestedDash)
                .accessibilityHidden(true)
        }
        .chartXSelection(value: $selection)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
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

    private func line(
        _ day: ProgressHistory.Day, _ value: Int, series: LocalizedStringResource, color: Color, dash: [CGFloat]
    ) -> some ChartContent {
        let name = String(localized: series)
        return LineMark(
            x: .value(LocalizedStringResource("stats.axis.day", table: "Stats"), day.date, unit: .day),
            y: .value(LocalizedStringResource("stats.axis.count", table: "Stats"), value),
            series: .value(LocalizedStringResource("stats.growth.title", table: "Stats"), name)
        )
        .foregroundStyle(color)
        .lineStyle(StrokeStyle(lineWidth: 2, dash: dash))
    }

    private func summary(_ day: ProgressHistory.Day?) -> String {
        String(localized: "stats.count.finished \(day?.finished ?? 0)", table: "Stats") + ", "
            + String(localized: "stats.count.harvested \(day?.harvested ?? 0)", table: "Stats")
    }
}

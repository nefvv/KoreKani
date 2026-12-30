import SwiftUI
import Charts
import KoreanCore

/// The 24-hour review forecast (R2.4): one bar per hour, the cumulative number above bars that
/// have reviews. Hours come from the buckets, so the chart never reads the system clock.
struct HomeForecastChart: View {
    let forecast: ReviewForecast
    @Environment(\.theme) private var theme
    /// Grows with Dynamic Type so the axis and count labels keep room for the bars.
    @ScaledMetric(relativeTo: .caption2) private var height: CGFloat = 140

    /// The highest bar plus room for the number above it, which else stands in the card's title.
    private var highestValue: Double {
        Double(max(1, forecast.buckets.map(\.count).max() ?? 1)) * 1.2
    }

    var body: some View {
        Chart(forecast.buckets) { bucket in
            BarMark(
                x: .value(LocalizedStringResource("home.forecast.hour", table: "Home"), bucket.start, unit: .hour),
                y: .value(LocalizedStringResource("home.forecast.count", table: "Home"), bucket.count)
            )
            .foregroundStyle(theme.accent)
            .annotation(position: .top, spacing: 2) {
                if bucket.count > 0 {
                    Text(verbatim: String(bucket.cumulative))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(theme.secondaryText)
                }
            }
            .accessibilityLabel(Text(bucket.start, format: .dateTime.hour()))
            .accessibilityValue(Text("home.forecast.value \(bucket.count) \(bucket.cumulative)", tableName: "Home"))
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: 6)) { _ in
                AxisGridLine().foregroundStyle(theme.border)
                AxisValueLabel(format: .dateTime.hour()).foregroundStyle(theme.secondaryText)
            }
        }
        .chartYAxis(.hidden)
        .chartYScale(domain: 0...highestValue)
        .frame(height: height)
    }
}

import SwiftUI
import Charts
import KoreanCore

/// The 24-hour review forecast (R2.4): one bar per hour, the cumulative number above bars that
/// have reviews. Hours come from the buckets, so the chart never reads the system clock.
struct HomeForecastChart: View {
    let forecast: ReviewForecast
    /// Grows with Dynamic Type so the axis and count labels keep room for the bars.
    @ScaledMetric(relativeTo: .caption2) private var height: CGFloat = 140

    var body: some View {
        Chart(forecast.buckets) { bucket in
            BarMark(
                x: .value(LocalizedStringResource("home.forecast.hour", table: "Home"), bucket.start, unit: .hour),
                y: .value(LocalizedStringResource("home.forecast.count", table: "Home"), bucket.count)
            )
            .foregroundStyle(Color.accentColor)
            .annotation(position: .top, spacing: 2) {
                if bucket.count > 0 {
                    Text(verbatim: String(bucket.cumulative))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityLabel(Text(bucket.start, format: .dateTime.hour()))
            .accessibilityValue(Text("home.forecast.value \(bucket.count) \(bucket.cumulative)", tableName: "Home"))
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: 6)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.hour())
            }
        }
        .chartYAxis(.hidden)
        .chartYScale(domain: 0...max(1, forecast.buckets.map(\.count).max() ?? 1))
        .frame(height: height)
    }
}

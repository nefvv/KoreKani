import SwiftUI

/// "Urlaubsmodus" (R17.2): replaces the primary card, forecast and practice card while vacation
/// mode is on. The start is shown as an absolute date and time, never relative (R12.2).
struct HomeVacationCard: View {
    @Environment(AppModel.self) private var model
    let since: Date

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Label {
                    Text("home.vacation.title", tableName: "Home").font(.title3.weight(.semibold))
                } icon: {
                    Image(systemName: "beach.umbrella").foregroundStyle(.tint)
                }
                .accessibilityAddTraits(.isHeader)
                Text("home.vacation.since \(since.formatted(date: .abbreviated, time: .shortened))", tableName: "Home")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button { model.endVacation() } label: {
                    Text("home.vacation.end", tableName: "Home")
                }
                .primaryButtonStyle()
            }
        }
    }
}

#if DEBUG
#Preview("Vacation card") {
    ScrollView { HomeVacationCard(since: AppModel.previewDate).padding() }
        .background(Color(.systemGroupedBackground))
        .environment(AppModel.onVacation)
}

#Preview("Vacation card, dark, large text") {
    ScrollView { HomeVacationCard(since: AppModel.previewDate).padding() }
        .background(Color(.systemGroupedBackground))
        .environment(AppModel.onVacation)
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility3)
}
#endif

import SwiftUI

/// "Urlaubsmodus" (R17.2): replaces the primary card, forecast and practice card while vacation
/// mode is on. The start is shown as an absolute date and time, never relative (R12.2).
struct HomeVacationCard: View {
    @Environment(AppModel.self) private var model
    let since: Date
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Label {
                        Text("home.vacation.title", tableName: "Home").font(.title3.weight(.semibold))
                    } icon: {
                        Image(systemName: "beach.umbrella").foregroundStyle(theme.tint)
                    }
                    .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    if !typeSize.isAccessibilitySize {
                        MascotView(mood: .sleeping, size: 56)
                    }
                }
                Text("home.vacation.since \(since.formatted(date: .abbreviated, time: .shortened))", tableName: "Home")
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryText)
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
        .themedScreen()
        .appEnvironment(AppModel.onVacation)
}

#Preview("Vacation card, dark, large text") {
    ScrollView { HomeVacationCard(since: AppModel.previewDate).padding() }
        .themedScreen()
        .appEnvironment(AppModel.onVacation)
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility3)
}
#endif

import SwiftUI
import KoreanCore

/// "Üben" (R15.1): shown below the primary card when no reviews are due. One secondary button
/// per practice set that has words; practice never changes stages (R15.3).
struct HomePracticeCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.startSession) private var startSession
    @Environment(\.theme) private var theme

    var body: some View {
        let recent = model.practiceCount(.recentLessons)
        let harvested = model.practiceCount(.harvested)
        let difficult = model.practiceCount(.difficult)
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Label {
                    Text("home.practice.title", tableName: "Home").font(.headline)
                } icon: {
                    Image(systemName: "dumbbell").foregroundStyle(theme.tint)
                }
                .accessibilityAddTraits(.isHeader)
                Text("home.practice.subtitle", tableName: "Home")
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryText)
                if recent > 0 {
                    Button { startSession(.practiceRecent) } label: {
                        Text("home.practice.recent \(recent)", tableName: "Home")
                    }
                    .secondaryButtonStyle()
                }
                if difficult > 0 {
                    Button { startSession(.practiceDifficult) } label: {
                        Text("home.practice.difficult \(difficult)", tableName: "Home")
                    }
                    .secondaryButtonStyle()
                }
                if harvested > 0 {
                    Button { startSession(.practiceHarvested) } label: {
                        Text("home.practice.harvested \(harvested)", tableName: "Home")
                    }
                    .secondaryButtonStyle()
                }
            }
        }
    }
}

#if DEBUG
#Preview("Üben") {
    ScrollView { HomePracticeCard().padding() }
        .themedScreen()
        .appEnvironment(AppModel.everythingLearned)
}

#Preview("Üben, Pop, dark") {
    ScrollView { HomePracticeCard().environment(\.theme, .pop).padding() }
        .themedScreen()
        .appEnvironment(AppModel.everythingLearned)
        .preferredColorScheme(.dark)
}
#endif

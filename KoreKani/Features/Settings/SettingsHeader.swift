import SwiftUI

/// Top of the settings overview: Kani (if shown), the app's name, level and learned words.
struct SettingsHeader: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 4) {
            MascotView(mood: .idle, size: 72)
            Text(verbatim: "KoreKani")
                .font(.title2.weight(.bold))
                .foregroundStyle(theme.text)
            if let level = model.currentLevel {
                Text("settings.header.level \(level)", tableName: "Settings")
                    .themedSecondary()
            }
            Text("settings.header.learned \(model.learnedWordCount)", tableName: "Settings")
                .themedSecondary()
        }
        .font(.subheadline)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

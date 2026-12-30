import SwiftUI

/// "Über KoreKani": versions, font licences and the word source.
struct SettingsAboutView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    Text(verbatim: model.appVersion).themedSecondary()
                } label: {
                    Text("settings.about.appVersion", tableName: "Settings")
                }
                .accessibilityElement(children: .combine)
                LabeledContent {
                    Text(verbatim: model.contentVersion).themedSecondary()
                } label: {
                    Text("settings.about.contentVersion", tableName: "Settings")
                }
                // Alone, "1.0.0" says nothing to a VoiceOver user (accessibility audit).
                .accessibilityElement(children: .combine)
                NavigationLink {
                    FontLicensesView()
                } label: {
                    Text("settings.about.fontLicenses", tableName: "Settings")
                }
                .accessibilityIdentifier("settings-font-licenses")
            } footer: {
                // KOGL Type 1 asks for the source (content.md §5).
                Text("settings.about.wordSource", tableName: "Settings").themedSecondary()
            }.themedRows()
        }
        .themedList()
        .navigationTitle(Text("settings.topic.about", tableName: "Settings"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

#if DEBUG
#Preview {
    NavigationStack { SettingsAboutView() }.appEnvironment(AppModel.nothingDue)
}
#endif

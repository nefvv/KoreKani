import SwiftUI

/// "Daten & Sicherung": backup (R27), "Vorwissen" (R13) and, last, the progress reset (R8.2).
struct SettingsDataView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @State private var confirmingReset = false
    @State private var confirmingResetAgain = false

    var body: some View {
        Form {
            BackupSection()
            knownSection
            resetSection
        }
        .themedList()
        .navigationTitle(Text("settings.topic.data", tableName: "Settings"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(Text("settings.reset.first.title", tableName: "Settings"), isPresented: $confirmingReset) {
            Button(role: .cancel) {} label: { Text("common.cancel") }
            Button(role: .destructive) {
                confirmingResetAgain = true
            } label: { Text("common.next") }
        } message: {
            Text("settings.reset.first.message", tableName: "Settings")
        }
        .alert(Text("settings.reset.second.title", tableName: "Settings"), isPresented: $confirmingResetAgain) {
            Button(role: .cancel) {} label: { Text("common.cancel") }
            Button(role: .destructive) {
                model.resetProgress()
            } label: { Text("settings.reset.second.confirm", tableName: "Settings") }
        } message: {
            Text("settings.reset.second.message", tableName: "Settings")
        }
    }

    /// R13.1: findable, but not on Home or in onboarding.
    private var knownSection: some View {
        Section {
            NavigationLink {
                KnownWordsView()
            } label: {
                Text("settings.known", tableName: "Settings")
            }
        } footer: {
            Text("settings.known.footer", tableName: "Settings").themedSecondary()
        }.themedRows()
    }

    private var resetSection: some View {
        Section {
            Button(role: .destructive) {
                confirmingReset = true
            } label: {
                Text("settings.reset", tableName: "Settings").foregroundStyle(theme.error)
            }
        }.themedRows()
    }
}

#if DEBUG
#Preview {
    NavigationStack { SettingsDataView() }.appEnvironment(AppModel.nothingDue)
}
#endif

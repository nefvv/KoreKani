import SwiftUI

/// "Lern-Sperre" as its own page.
struct SettingsLockView: View {
    var body: some View {
        Form {
            LearningLockSettingsSection()
        }
        .themedList()
        .navigationTitle(Text("learninglock.settings.header", tableName: "LearningLock"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

#if DEBUG
#Preview {
    NavigationStack { SettingsLockView() }.appEnvironment(AppModel.lockOn)
}
#endif

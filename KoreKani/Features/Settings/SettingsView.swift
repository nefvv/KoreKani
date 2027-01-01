import SwiftUI

/// The Einstellungen tab (T6.8, R8, R32): a short overview with one row per topic. Every setting is
/// on the topic's own page. Shown inside `RootView`'s `NavigationStack`.
/// Controls use their label-closure forms because bare-key initializers read `Localizable` only.
struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section {
                SettingsHeader()
                    .listRowBackground(Color.clear)
            }
            Section {
                ForEach(SettingsTopic.allCases) { topic in
                    NavigationLink {
                        destination(topic)
                    } label: {
                        SettingsTopicRow(topic: topic)
                    }
                    .accessibilityIdentifier(topic.identifier)
                }
            }.themedRows()
            #if DEBUG
            Section {
                NavigationLink {
                    DebugMenuView()
                } label: {
                    Text("settings.debug", tableName: "Settings")
                }
            }.themedRows()
            #endif
        }
        .themedList()
        .navigationTitle(Text("tab.settings"))
        // The "Erinnerungen & Pausen" row says when notifications are switched off in iOS.
        .task { await model.refreshReminderAuthorization() }
    }

    @ViewBuilder private func destination(_ topic: SettingsTopic) -> some View {
        switch topic {
        case .learning: SettingsLearningView()
        case .sound: SettingsSoundView()
        case .appearance: AppearanceView()
        case .pauses: SettingsPausesView()
        case .lock: SettingsLockView()
        case .data: SettingsDataView()
        case .guide: SystemGuideView()
        case .about: SettingsAboutView()
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack { SettingsView() }.appEnvironment(AppModel.nothingDue)
}

#Preview("Vacation") {
    NavigationStack { SettingsView() }.appEnvironment(AppModel.onVacation)
}

#Preview("Large text, dark") {
    NavigationStack { SettingsView() }
        .appEnvironment(AppModel.lockOn)
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility3)
}
#endif

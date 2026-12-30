import SwiftUI

/// "Erinnerungen & Pausen": the daily reminder (R9) and vacation mode (R17).
struct SettingsPausesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            remindersSection
            vacationSection
        }
        .themedList()
        .navigationTitle(Text("settings.topic.pauses", tableName: "Settings"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.refreshReminderAuthorization() }
    }

    private var remindersSection: some View {
        Section {
            // The new value is stored right away so the switch does not snap back while the
            // task waits for the permission prompt; `setRemindersEnabled` turns it off again
            // when the request is declined, and reschedules.
            Toggle(isOn: Binding(
                get: { model.settings.remindersEnabled },
                set: { newValue in
                    model.settings.remindersEnabled = newValue
                    Task { await model.setRemindersEnabled(newValue) }
                }
            )) {
                Text("settings.reminders", tableName: "Settings")
            }
            if model.settings.remindersEnabled {
                // The label as plain content next to a label-less picker: the DatePicker's own label
                // did not fully follow Dynamic Type (accessibility audit, 2026-12-18).
                LabeledContent {
                    DatePicker(selection: Bindable(model).reminderTime, displayedComponents: .hourAndMinute) {
                        Text("settings.reminders.time", tableName: "Settings")
                    }
                    .labelsHidden()
                } label: {
                    Text("settings.reminders.time", tableName: "Settings")
                }
            }
            if model.showsReminderPermissionHint {
                Text("settings.reminders.hint", tableName: "Settings")
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryText)
                Button {
                    openURL(SystemSettings.notificationSettingsURL)
                } label: {
                    Label {
                        Text("settings.reminders.openSettings", tableName: "Settings")
                    } icon: {
                        Image(systemName: "gear")
                    }
                }
            }
        }.themedRows()
    }

    /// R17.1. The switch reads and writes through `AppModel`, which moves the reviews on the way out.
    private var vacationSection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { model.isOnVacation },
                set: { isOn in
                    if isOn { model.startVacation() } else { model.endVacation() }
                }
            )) {
                Text("settings.vacation", tableName: "Settings")
            }
        } footer: {
            Text("settings.vacation.footer", tableName: "Settings").themedSecondary()
        }.themedRows()
    }
}

#if DEBUG
#Preview("Vacation") {
    NavigationStack { SettingsPausesView() }.appEnvironment(AppModel.onVacation)
}

/// R9.4: reminders on, notifications denied in iOS Settings.
#Preview("Permission denied") {
    let model = AppModel.preview(reminders: InMemoryReminderScheduler(status: .denied))
    model.settings.remindersEnabled = true
    return NavigationStack { SettingsPausesView() }.appEnvironment(model)
}
#endif

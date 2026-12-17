import SwiftUI

/// The Einstellungen tab (T6.8, R8, R9.4). Shown inside `RootView`'s `NavigationStack`.
/// Controls use their label-closure forms because bare-key initializers read `Localizable` only.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @Environment(\.theme) private var theme
    @State private var confirmingReset = false
    @State private var confirmingResetAgain = false

    var body: some View {
        @Bindable var model = model
        Form {
            learningSection(settings: model.settings)
            appearanceSection
            playbackSections(settings: model.settings)
            remindersSection(model: model)
            vacationSection(model: model)
            LearningLockSettingsSection()
            resetSection
            knownSection
            aboutSection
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
        .task { await model.refreshReminderAuthorization() }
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

    private func learningSection(settings: AppSettings) -> some View {
        @Bindable var settings = settings
        return Section {
            Picker(selection: $settings.lessonBatchSize) {
                ForEach(AppSettings.lessonBatchSizeOptions, id: \.self) { size in
                    Text(size.formatted()).tag(size)
                }
            } label: {
                Text("settings.batchSize", tableName: "Settings")
            }
            Picker(selection: $settings.koreanInput) {
                Text("settings.koreanInput.auto", tableName: "Settings").tag(KoreanInputMode.auto)
                Text("settings.koreanInput.tiles", tableName: "Settings").tag(KoreanInputMode.tiles)
            } label: {
                Text("settings.koreanInput", tableName: "Settings")
            }
            Toggle(isOn: $settings.allowCorrection) {
                Text("settings.allowCorrection", tableName: "Settings")
            }
        } header: {
            Text("settings.section.learning", tableName: "Settings")
        }.themedRows()
    }

    /// R22.1, R22.4: one row with the current design, leading to `AppearanceView`.
    private var appearanceSection: some View {
        Section {
            NavigationLink {
                AppearanceView()
            } label: {
                LabeledContent {
                    Text(model.settings.theme.displayName)
                } label: {
                    Text("settings.appearance", tableName: "Settings")
                }
            }
            .accessibilityIdentifier("settings-appearance")
        } header: {
            Text("settings.section.appearance", tableName: "Settings")
        }.themedRows()
    }

    /// Own sections so each toggle has its own footer.
    private func playbackSections(settings: AppSettings) -> some View {
        @Bindable var settings = settings
        return Group {
            Section {
                Toggle(isOn: $settings.autoPlayAudio) {
                    Text("settings.autoPlayAudio", tableName: "Settings")
                }
            } footer: {
                Text("settings.autoPlayAudio.footer", tableName: "Settings")
            }.themedRows()
            Section {
                Toggle(isOn: $settings.speedMode) {
                    Text("settings.speedMode", tableName: "Settings")
                }
            } footer: {
                Text("settings.speedMode.footer", tableName: "Settings")
            }.themedRows()
        }
    }

    private func remindersSection(model: AppModel) -> some View {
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
                DatePicker(selection: Bindable(model).reminderTime, displayedComponents: .hourAndMinute) {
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
        } header: {
            Text("settings.section.reminders", tableName: "Settings")
        }.themedRows()
    }

    /// R17.1. The switch reads and writes through `AppModel`, which moves the reviews on the way out.
    private func vacationSection(model: AppModel) -> some View {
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
            Text("settings.vacation.footer", tableName: "Settings")
        }.themedRows()
    }

    private var resetSection: some View {
        Section {
            Button(role: .destructive) {
                confirmingReset = true
            } label: {
                Text("settings.reset", tableName: "Settings")
            }
        }.themedRows()
    }

    /// R13.1: findable, but in its own section near the end and not on Home or in onboarding.
    private var knownSection: some View {
        Section {
            NavigationLink {
                KnownWordsView()
            } label: {
                Text("settings.known", tableName: "Settings")
            }
        } footer: {
            Text("settings.known.footer", tableName: "Settings")
        }.themedRows()
    }

    private var aboutSection: some View {
        Section {
            LabeledContent {
                Text(verbatim: model.appVersion)
            } label: {
                Text("settings.about.appVersion", tableName: "Settings")
            }
            LabeledContent {
                Text(verbatim: model.contentVersion)
            } label: {
                Text("settings.about.contentVersion", tableName: "Settings")
            }
            NavigationLink {
                FontLicensesView()
            } label: {
                Text("settings.about.fontLicenses", tableName: "Settings")
            }
            .accessibilityIdentifier("settings-font-licenses")
        } header: {
            Text("settings.section.about", tableName: "Settings")
        } footer: {
            // KOGL Type 1 asks for the source (content.md §5).
            Text("settings.about.wordSource", tableName: "Settings")
        }.themedRows()
    }
}

#if DEBUG
#Preview {
    NavigationStack { SettingsView() }.environment(AppModel.firstLaunch)
}

#Preview("Vacation") {
    NavigationStack { SettingsView() }.environment(AppModel.onVacation)
}

#Preview("Lern-Sperre on") {
    NavigationStack { SettingsView() }.environment(AppModel.lockOn)
}

/// R9.4: reminders on, notifications denied in iOS Settings.
#Preview("Permission denied") {
    let model = AppModel.preview(reminders: InMemoryReminderScheduler(status: .denied))
    model.settings.remindersEnabled = true
    return NavigationStack { SettingsView() }.environment(model)
}
#endif

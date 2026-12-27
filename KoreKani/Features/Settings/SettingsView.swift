import SwiftUI

/// The Einstellungen tab (T6.8, R8, R9.4). Shown inside `RootView`'s `NavigationStack`.
/// Controls use their label-closure forms because bare-key initializers read `Localizable` only.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @Environment(\.theme) private var theme
    @Environment(\.pronouncer) private var pronouncer
    @State private var confirmingReset = false
    @State private var confirmingResetAgain = false
    /// nil until the voice lookup finished (R19.2); the footer only shows for `false`.
    @State private var hasMaleVoice: Bool?

    var body: some View {
        @Bindable var model = model
        Form {
            learningSection(settings: model.settings)
            appearanceSection
            playbackSections(settings: model.settings)
            remindersSection(model: model)
            vacationSection(model: model)
            LearningLockSettingsSection()
            BackupSection()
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
        .task { hasMaleVoice = await pronouncer.hasMaleVoice() }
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

    /// R10.5, R10.6: Korean should be typed, but no Korean keyboard is active. The keyboard list is not
    /// observable, so `now` (refreshed on activation) is read to check again after the learner
    /// added the keyboard in iOS Settings.
    private var needsKoreanKeyboard: Bool {
        _ = model.now
        return model.prefersTypingKorean && !model.koreanKeyboardAvailable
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
            .legiblePickerStyle()
            Toggle(isOn: $settings.alwaysWrite) {
                Text("settings.alwaysWrite", tableName: "Settings")
            }
            .accessibilityIdentifier("always-write-toggle")
            Picker(selection: $settings.koreanInput) {
                Text("settings.koreanInput.auto", tableName: "Settings").tag(KoreanInputMode.auto)
                Text("settings.koreanInput.tiles", tableName: "Settings").tag(KoreanInputMode.tiles)
                Text("settings.koreanInput.keyboard", tableName: "Settings").tag(KoreanInputMode.keyboard)
            } label: {
                Text("settings.koreanInput", tableName: "Settings")
            }
            .legiblePickerStyle()
            if needsKoreanKeyboard {
                Text("settings.koreanInput.keyboard.hint", tableName: "Settings")
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryText)
            }
            Toggle(isOn: $settings.allowCorrection) {
                Text("settings.allowCorrection", tableName: "Settings")
            }
        } header: {
            Text("settings.section.learning", tableName: "Settings").themedSecondary()
        } footer: {
            Text("settings.alwaysWrite.footer", tableName: "Settings").themedSecondary()
        }.themedRows()
    }

    /// R22.1, R22.4: one row with the current design, leading to `AppearanceView`.
    private var appearanceSection: some View {
        Section {
            NavigationLink {
                AppearanceView()
            } label: {
                LabeledContent {
                    Text(model.settings.theme.displayName).themedSecondary()
                } label: {
                    Text("settings.appearance", tableName: "Settings")
                }
            }
            .accessibilityIdentifier("settings-appearance")
        } header: {
            Text("settings.section.appearance", tableName: "Settings").themedSecondary()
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
                Text("settings.autoPlayAudio.footer", tableName: "Settings").themedSecondary()
            }.themedRows()
            Section {
                Picker(selection: $settings.voice) {
                    Text("settings.voice.alternating", tableName: "Settings").tag(VoicePreference.alternating)
                    Text("settings.voice.female", tableName: "Settings").tag(VoicePreference.female)
                    Text("settings.voice.male", tableName: "Settings").tag(VoicePreference.male)
                } label: {
                    Text("settings.voice", tableName: "Settings")
                }
                .legiblePickerStyle()
                .accessibilityIdentifier("voice-picker")
            } footer: {
                if hasMaleVoice == false {
                    Text("settings.voice.footer.noMale", tableName: "Settings").themedSecondary()
                }
            }.themedRows()
            Section {
                Toggle(isOn: $settings.listening) {
                    Text("settings.listening", tableName: "Settings")
                }
                .accessibilityIdentifier("listening-toggle")
            } footer: {
                Text("settings.listening.footer", tableName: "Settings").themedSecondary()
            }.themedRows()
            Section {
                Toggle(isOn: $settings.speedMode) {
                    Text("settings.speedMode", tableName: "Settings")
                }
            } footer: {
                Text("settings.speedMode.footer", tableName: "Settings").themedSecondary()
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
        } header: {
            Text("settings.section.reminders", tableName: "Settings").themedSecondary()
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
            Text("settings.vacation.footer", tableName: "Settings").themedSecondary()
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
            Text("settings.known.footer", tableName: "Settings").themedSecondary()
        }.themedRows()
    }

    private var aboutSection: some View {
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
        } header: {
            Text("settings.section.about", tableName: "Settings").themedSecondary()
        } footer: {
            // KOGL Type 1 asks for the source (content.md §5).
            Text("settings.about.wordSource", tableName: "Settings").themedSecondary()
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

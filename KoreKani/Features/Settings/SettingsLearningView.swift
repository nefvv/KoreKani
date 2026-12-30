import SwiftUI

/// "Lernen": how lessons and reviews ask.
struct SettingsLearningView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme

    var body: some View {
        @Bindable var settings = model.settings
        Form {
            Section {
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
            } footer: {
                Text("settings.alwaysWrite.footer", tableName: "Settings").themedSecondary()
            }.themedRows()
            // Own sections so each toggle has its own footer.
            Section {
                Toggle(isOn: $settings.speedMode) {
                    Text("settings.speedMode", tableName: "Settings")
                }
            } footer: {
                Text("settings.speedMode.footer", tableName: "Settings").themedSecondary()
            }.themedRows()
            Section {
                Toggle(isOn: $settings.gapSentences) {
                    Text("settings.gapSentences", tableName: "Settings")
                }
                .accessibilityIdentifier("gap-sentences-toggle")
            } footer: {
                Text("settings.gapSentences.footer", tableName: "Settings").themedSecondary()
            }.themedRows()
            Section {
                Toggle(isOn: $settings.listening) {
                    Text("settings.listening", tableName: "Settings")
                }
                .accessibilityIdentifier("listening-toggle")
            } footer: {
                Text("settings.listening.footer", tableName: "Settings").themedSecondary()
            }.themedRows()
        }
        .themedList()
        .navigationTitle(Text("settings.topic.learning", tableName: "Settings"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// R10.5, R10.6: Korean should be typed, but no Korean keyboard is active. The keyboard list is not
    /// observable, so `now` (refreshed on activation) is read to check again after the learner
    /// added the keyboard in iOS Settings.
    private var needsKoreanKeyboard: Bool {
        _ = model.now
        return model.prefersTypingKorean && !model.koreanKeyboardAvailable
    }
}

#if DEBUG
#Preview {
    NavigationStack { SettingsLearningView() }.appEnvironment(AppModel.nothingDue)
}
#endif

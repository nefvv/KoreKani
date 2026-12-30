import SwiftUI

/// "Ton & Vibration" (R29.3) and the pronunciation.
struct SettingsSoundView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.pronouncer) private var pronouncer
    @Environment(\.feedbackPlayer) private var feedbackPlayer
    /// nil until the voice lookup finished (R19.2); the footer only shows for `false`.
    @State private var hasMaleVoice: Bool?

    var body: some View {
        @Bindable var settings = model.settings
        Form {
            Section {
                Toggle(isOn: $settings.sounds) {
                    Text("settings.sounds", tableName: "Settings")
                }
                .accessibilityIdentifier("sounds-toggle")
            } footer: {
                Text("settings.sounds.footer", tableName: "Settings").themedSecondary()
            }.themedRows()
            Section {
                Toggle(isOn: $settings.haptics) {
                    Text("settings.haptics", tableName: "Settings")
                }
                .accessibilityIdentifier("haptics-toggle")
            }.themedRows()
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
        }
        .themedList()
        .navigationTitle(Text("settings.topic.sound", tableName: "Settings"))
        .navigationBarTitleDisplayMode(.inline)
        .task { hasMaleVoice = await pronouncer.hasMaleVoice() }
        .onChange(of: model.settings.sounds) { _, isOn in playSample(if: isOn) }
        .onChange(of: model.settings.haptics) { _, isOn in playSample(if: isOn) }
    }

    /// Lets the learner hear or feel what was just switched on. One turn later, so the player has
    /// taken over the new setting first (`.appEnvironment` hands it on in its own `onChange`).
    private func playSample(if isOn: Bool) {
        guard isOn else { return }
        Task { feedbackPlayer.play(.correct) }
    }
}

#if DEBUG
#Preview {
    NavigationStack { SettingsSoundView() }.appEnvironment(AppModel.nothingDue)
}
#endif

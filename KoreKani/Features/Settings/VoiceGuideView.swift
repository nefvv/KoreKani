import SwiftUI

/// "Natürliche Stimmen" (R19.4): which Korean voices this iPhone has, how they sound, and how to
/// get better ones. An app cannot download system voices or open that page of the iOS settings.
struct VoiceGuideView: View {
    @Environment(\.pronouncer) private var pronouncer
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.theme) private var theme
    @State private var voices: VoicePicker?

    private static let sample = "안녕하세요. 오늘 날씨가 정말 좋네요!"

    var body: some View {
        Form {
            Section {
                row(Text("settings.voice.female", tableName: "Settings"), voice: voices?.female, gender: .female)
                row(Text("settings.voice.male", tableName: "Settings"), voice: voices?.male, gender: .male)
            } header: {
                Text("settings.voices.installed", tableName: "Settings").themedSecondary()
            }.themedRows()
            Section {
                step(1, Text("settings.voices.step1", tableName: "Settings"))
                step(2, Text("settings.voices.step2", tableName: "Settings"))
                step(3, Text("settings.voices.step3", tableName: "Settings"))
            } header: {
                Text("settings.voices.steps", tableName: "Settings").themedSecondary()
            } footer: {
                Text("settings.voices.footer", tableName: "Settings").themedSecondary()
            }.themedRows()
        }
        .themedList()
        .navigationTitle(Text("settings.voices", tableName: "Settings"))
        .navigationBarTitleDisplayMode(.inline)
        // Again after a visit to the iOS settings.
        .task(id: scenePhase) {
            if scenePhase == .active { voices = await pronouncer.installedVoices() }
        }
    }

    private func row(_ label: Text, voice: VoiceOption?, gender: VoiceGender) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                label
                Group {
                    if let voice {
                        Text(verbatim: "\(voice.name) · \(String(localized: voice.quality.label))")
                    } else {
                        Text("settings.voices.none", tableName: "Settings")
                    }
                }
                .font(.subheadline)
                .themedSecondary()
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            if voice != nil {
                Button { pronouncer.speak(Self.sample, as: gender) } label: {
                    Image(systemName: "speaker.wave.2").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(theme.tint)
                .accessibilityLabel(Text("settings.voices.play", tableName: "Settings"))
            }
        }
    }

    private func step(_ number: Int, _ text: Text) -> some View {
        Label { text } icon: { Image(systemName: "\(number).circle.fill").foregroundStyle(theme.tint) }
            .accessibilityElement(children: .combine)
    }
}

private extension VoiceQuality {
    var label: LocalizedStringResource {
        switch self {
        case .synthetic: LocalizedStringResource("settings.voices.quality.synthetic", table: "Settings")
        case .standard: LocalizedStringResource("settings.voices.quality.standard", table: "Settings")
        case .enhanced: LocalizedStringResource("settings.voices.quality.enhanced", table: "Settings")
        case .premium: LocalizedStringResource("settings.voices.quality.premium", table: "Settings")
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack { VoiceGuideView() }
        .environment(\.pronouncer, RecordingPronouncer())
        .appEnvironment(AppModel.nothingDue)
}
#endif

import SwiftUI

/// The one speaker button (R16.1, R16.2): speaks `text` with the system Korean voice. Icon only,
/// VoiceOver says "Aussprache anhören". Renders nothing when the device has no Korean voice.
struct SpeakButton: View {
    let text: String
    @Environment(\.pronouncer) private var pronouncer
    @Environment(\.theme) private var theme

    var body: some View {
        if pronouncer.isAvailable {
            Button {
                pronouncer.speak(text)
            } label: {
                Label {
                    Text("word.speak")
                } icon: {
                    Image(systemName: "speaker.wave.2")
                }
                .labelStyle(.iconOnly)
                .font(.title3)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .foregroundStyle(theme.tint)
        }
    }
}

#if DEBUG
#Preview("Sprecher") {
    HStack {
        KoreanText("물", size: .headline)
        SpeakButton(text: "물")
    }
    .environment(\.pronouncer, RecordingPronouncer(isAvailable: true))
}

#Preview("Ohne Stimme") {
    HStack {
        KoreanText("물", size: .headline)
        SpeakButton(text: "물")
    }
    .environment(\.pronouncer, RecordingPronouncer(isAvailable: false))
}
#endif

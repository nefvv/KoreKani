import SwiftUI
import UIKit

extension EnvironmentValues {
    /// The current design (R22). Set by `.appEnvironment(_:)` from `AppSettings.theme`.
    @Entry var theme: AppTheme = AppTheme.theme(for: .standard)
    /// The Korean font choice (R22.4). Set by `.appEnvironment(_:)`.
    @Entry var koreanFont: KoreanFont = .standard
    /// "Maskottchen zeigen" (R30.3). Set by `.appEnvironment(_:)`; `MascotView` reads it.
    @Entry var showsMascot = true
}

extension View {
    /// The one modifier for the app root and every presented sheet or cover: the model, the
    /// theme, the Korean font, the tint, the Latin font design and (Seoul bei Nacht) dark mode.
    /// Presented content must get this instead of a bare `.environment(model)` (T12.1).
    func appEnvironment(_ model: AppModel) -> some View {
        modifier(AppEnvironment(model: model))
    }

    /// Theme background and backdrop (R22.7) behind the screen (ignoring the safe areas); lists and forms show it
    /// instead of their grouped background.
    func themedScreen() -> some View {
        modifier(ThemedScreen(setsTextColor: true))
    }

    /// Like `themedScreen()` for a `Form` or `List`, without the text colour: a foreground style on
    /// the container would turn the tinted buttons, links and pickers into plain text (R22.5).
    func themedList() -> some View {
        modifier(ThemedScreen(setsTextColor: false))
    }

    /// Theme surface behind the rows of a `Section` (put it on the `Section`).
    func themedRows() -> some View {
        modifier(ThemedRows())
    }

    /// Menu picker, but a pushed list at accessibility text sizes: a menu's value is cut to
    /// "Auto…atisch" there, a navigation row wraps it.
    func legiblePickerStyle() -> some View {
        modifier(LegiblePickerStyle())
    }

    /// Theme secondary text colour for Form/List section headers, footers and row values: the system
    /// secondary label is a bit under 4.5:1 on some theme surfaces (accessibility audit, T7.1).
    func themedSecondary() -> some View {
        modifier(ThemedSecondary())
    }
}

private struct AppEnvironment: ViewModifier {
    let model: AppModel

    func body(content: Content) -> some View {
        let theme = AppTheme.theme(for: model.settings.theme)
        content
            .environment(model)
            .environment(\.theme, theme)
            .environment(\.koreanFont, model.settings.koreanFont)
            .environment(\.showsMascot, model.settings.showsMascot)
            .environment(\.feedbackPlayer, SystemFeedback.shared)
            .onChange(of: [model.settings.sounds, model.settings.soundsWhenMuted, model.settings.haptics], initial: true) {
                SystemFeedback.shared.playsSounds = model.settings.sounds
                SystemFeedback.shared.playsWhenMuted = model.settings.soundsWhenMuted
                SystemFeedback.shared.vibrates = model.settings.haptics
            }
            .tint(theme.tint)
            .fontDesign(theme.latinDesign)
            .onChange(of: theme.id, initial: true) { WindowTheme.apply(theme) }
    }
}

private struct ThemedScreen: ViewModifier {
    let setsTextColor: Bool
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .modifier(TextColor(enabled: setsTextColor))
            .background { ThemeBackground().ignoresSafeArea() }
    }
}

private struct TextColor: ViewModifier {
    let enabled: Bool
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        if enabled { content.foregroundStyle(theme.text) } else { content }
    }
}

private struct LegiblePickerStyle: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize

    @ViewBuilder func body(content: Content) -> some View {
        if typeSize.isAccessibilitySize {
            content.pickerStyle(.navigationLink)
        } else {
            content.pickerStyle(.menu)
        }
    }
}

private struct ThemedSecondary: ViewModifier {
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content.foregroundStyle(theme.secondaryText)
    }
}

private struct ThemedRows: ViewModifier {
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content.listRowBackground(theme.surface)
    }
}

/// SwiftUI's `.tint` and `.preferredColorScheme` do not reliably reach UIKit: alerts and dialogs
/// use the window's tint, and a window that was forced dark stays dark. This sets both on every
/// window of the app when the theme changes.
@MainActor enum WindowTheme {
    static func apply(_ theme: AppTheme) {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows {
                window.overrideUserInterfaceStyle = theme.forcesDark ? .dark : .unspecified
                window.tintColor = theme.palette.tint.uiColor
            }
        }
    }
}

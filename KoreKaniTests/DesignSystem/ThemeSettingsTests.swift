import SwiftUI
import Testing
import UIKit
@testable import KoreKani

/// T16.1: theme and Korean font settings, font registration.
@MainActor
struct ThemeSettingsTests {
    @Test func defaults() {
        let settings = AppSettings(defaults: Fixture.defaults())
        #expect(settings.theme == .garten)
        #expect(settings.koreanFont == .standard)
    }

    @Test func valuesPersistAsRawStrings() {
        let defaults = Fixture.defaults()
        let settings = AppSettings(defaults: defaults)
        settings.theme = .nacht
        settings.koreanFont = .doHyeon
        #expect(defaults.string(forKey: "settings.theme") == "nacht")
        #expect(defaults.string(forKey: "settings.koreanFont") == "doHyeon")
        let reloaded = AppSettings(defaults: defaults)
        #expect(reloaded.theme == .nacht)
        #expect(reloaded.koreanFont == .doHyeon)
    }

    @Test func unknownStoredValuesFallBack() {
        let defaults = Fixture.defaults()
        defaults.set("neon", forKey: "settings.theme")
        defaults.set("comicSans", forKey: "settings.koreanFont")
        let settings = AppSettings(defaults: defaults)
        #expect(settings.theme == .garten)
        #expect(settings.koreanFont == .standard)
    }

    @Test func bundledFontsResolveAfterRegistration() {
        #expect(FontRegistry.registerBundledFonts() >= 5)
        for font in KoreanFont.allCases {
            guard let name = font.postScriptName else { continue }
            #expect(UIFont(name: name, size: 20) != nil, "\(name) not registered")
        }
        #expect(UIFont(name: "NanumMyeongjoBold", size: 20) != nil)
    }

    @Test func everyThemeIDHasItsTheme() {
        for id in ThemeID.allCases { #expect(AppTheme.theme(for: id).id == id) }
        #expect(ThemeID.allCases.filter { AppTheme.theme(for: $0).forcesDark } == [.nacht])
    }
}

import Testing
@testable import KoreKani

@MainActor
struct SettingsTopicTests {
    private func model() -> AppModel {
        AppModel.preview(defaults: Fixture.defaults())
    }

    @Test func overviewIdentifiersAreStable() {
        #expect(SettingsTopic.allCases.map(\.identifier) == [
            "settings-learning", "settings-sound", "settings-appearance", "settings-pauses",
            "settings-lock", "settings-data", "settings-guide", "settings-about",
        ])
    }

    @Test func summariesFollowTheSettings() {
        let model = model()
        model.settings.lessonBatchSize = 8
        #expect(SettingsTopic.learning.summary(model).contains("8"))

        let both = SettingsTopic.sound.summary(model)
        model.settings.sounds = false
        let hapticsOnly = SettingsTopic.sound.summary(model)
        model.settings.haptics = false
        #expect(Set([both, hapticsOnly, SettingsTopic.sound.summary(model)]).count == 3)

        let noReminder = SettingsTopic.pauses.summary(model)
        model.startVacation()
        #expect(SettingsTopic.pauses.summary(model) != noReminder)
    }
}

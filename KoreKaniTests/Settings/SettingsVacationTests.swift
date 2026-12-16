import Foundation
import Testing
@testable import KoreKani

/// R17.1 and R16.3: the settings behind the two toggles.
@MainActor
struct SettingsVacationTests {
    @Test func vacationToggleFollowsTheModel() {
        let model = AppModel.preview(defaults: Fixture.defaults())
        #expect(!model.isOnVacation)
        model.startVacation()
        #expect(model.isOnVacation)
        model.endVacation()
        #expect(!model.isOnVacation)
    }

    @Test func autoPlayDefaultsToOffAndIsStored() {
        let model = AppModel.preview(defaults: Fixture.defaults())
        #expect(!model.settings.autoPlayAudio)
        model.settings.autoPlayAudio = true
        #expect(model.settings.autoPlayAudio)
    }
}

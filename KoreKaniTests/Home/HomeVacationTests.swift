import Foundation
import Testing
@testable import KoreKani

/// R17.2: the ready-made preview state behind the Home vacation card.
@MainActor
struct HomeVacationTests {
    @Test func onVacationPresetShowsTheVacationCard() {
        let model = AppModel.onVacation
        #expect(model.isOnVacation)
        #expect(model.homeAction == .vacation(since: AppModel.previewDate.addingTimeInterval(-2 * 86_400)))
        #expect(model.dueCount == 0)
        #expect(!model.showsPractice)
    }

    @Test func endingVacationFromTheCardBringsBackTheNormalHome() {
        let model = AppModel.onVacation
        model.endVacation()
        #expect(!model.isOnVacation)
        if case .vacation = model.homeAction { Issue.record("still on vacation") }
    }
}

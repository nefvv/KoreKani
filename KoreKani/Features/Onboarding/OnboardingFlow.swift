import Observation

/// Page and finishing logic of onboarding, kept out of the view so it can be tested.
@Observable @MainActor
final class OnboardingFlow {
    static let pageCount = 3
    static let defaultBatchSize = 5

    var page: Int

    init(page: Int = 0) { self.page = page }

    var isLastPage: Bool { page >= Self.pageCount - 1 }

    func next() {
        if !isLastPage { page += 1 }
    }

    /// "Überspringen": the defaults (batch size 5, reminders off), then done (R1.2).
    /// Reminders are only switched off when they were switched on, so nothing is requested.
    func skip(model: AppModel) async {
        model.settings.lessonBatchSize = Self.defaultBatchSize
        if model.settings.remindersEnabled { await model.setRemindersEnabled(false) }
        finish(model: model)
    }

    /// "Los geht's": keeps the choices made on the last page.
    func finish(model: AppModel) {
        model.settings.onboardingDone = true
    }
}

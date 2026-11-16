import Testing
@testable import KoreKani

@MainActor
struct OnboardingFlowTests {
    private func model() -> AppModel { AppModel.preview(defaults: Fixture.defaults()) }

    @Test func pagesAdvanceAndStopAtLast() {
        let flow = OnboardingFlow()
        #expect(!flow.isLastPage)
        flow.next(); flow.next(); flow.next()
        #expect(flow.page == 2)
        #expect(flow.isLastPage)
    }

    @Test func skipAppliesDefaultsAndFinishes() async {
        let model = model()
        model.settings.lessonBatchSize = 10
        await OnboardingFlow().skip(model: model)
        #expect(model.settings.lessonBatchSize == 5)
        #expect(!model.settings.remindersEnabled)
        #expect(model.settings.onboardingDone)
    }

    @Test func skipSwitchesRemindersOff() async {
        let model = model()
        model.settings.remindersEnabled = true
        await OnboardingFlow().skip(model: model)
        #expect(!model.settings.remindersEnabled)
    }

    /// R1.5: paging through and skipping never asks for notification permission.
    @Test func pagingAndSkippingNeverAskPermission() async {
        let reminders = InMemoryReminderScheduler(status: .notDetermined)
        let model = AppModel.preview(defaults: Fixture.defaults(), reminders: reminders)
        let flow = OnboardingFlow()
        flow.next(); flow.next()
        await flow.skip(model: model)
        #expect(reminders.requestCount == 0)
        #expect(model.settings.onboardingDone)
    }

    /// R1.2 on the last page: choices made there are undone by "Überspringen".
    @Test func skipOnLastPageDropsChoices() async {
        let reminders = InMemoryReminderScheduler(status: .notDetermined)
        let model = AppModel.preview(defaults: Fixture.defaults(), reminders: reminders)
        let flow = OnboardingFlow(page: 2)
        model.settings.lessonBatchSize = 3
        await model.setRemindersEnabled(true)
        #expect(reminders.requestCount == 1)
        await flow.skip(model: model)
        #expect(model.settings.lessonBatchSize == 5)
        #expect(!model.settings.remindersEnabled)
        #expect(reminders.pending.isEmpty)
        #expect(reminders.requestCount == 1)
    }

    @Test func finishKeepsChoices() {
        let model = model()
        model.settings.lessonBatchSize = 8
        OnboardingFlow(page: 2).finish(model: model)
        #expect(model.settings.lessonBatchSize == 8)
        #expect(model.settings.onboardingDone)
    }
}

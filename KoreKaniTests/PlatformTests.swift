import Foundation
import Testing
import UserNotifications
import KoreanCore
@testable import KoreKani

@MainActor
struct PlatformTests {
    // MARK: keyboard selection (design §9)

    @Test func recallPicksTheFirstKoreanKeyboard() {
        let languages: [String?] = ["en-US", "ko-KR", "de-DE"]
        #expect(KeyboardLanguage.preferredIndex(recall: true, locale: "de", in: languages) == 1)
    }

    @Test func meaningPicksTheContentLocaleThenAnyNonKorean() {
        #expect(KeyboardLanguage.preferredIndex(recall: false, locale: "de", in: ["ko-KR", "en-US", "de-DE"]) == 2)
        #expect(KeyboardLanguage.preferredIndex(recall: false, locale: "de", in: ["ko-KR", "en-US"]) == 1)
    }

    @Test func nothingFitsReturnsNil() {
        #expect(KeyboardLanguage.preferredIndex(recall: true, locale: "de", in: ["en-US", nil]) == nil)
        #expect(KeyboardLanguage.preferredIndex(recall: false, locale: "de", in: ["ko-KR"]) == nil)
    }

    @Test func fitAndDetection() {
        #expect(KeyboardLanguage.containsKorean(["en-US", "ko-KR"]))
        #expect(!KeyboardLanguage.containsKorean(["en-US", nil]))
        #expect(KeyboardLanguage.fits(recall: true, language: "ko-KR"))
        #expect(!KeyboardLanguage.fits(recall: true, language: "de-DE"))
        #expect(KeyboardLanguage.fits(recall: false, language: "de-DE"))
        #expect(!KeyboardLanguage.fits(recall: false, language: "ko-KR"))
    }

    // MARK: notification requests (design §9, R9.2)

    @Test func requestIsNonRepeatingWithTheReminderId() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let entry = ReminderEntry(index: 3, fireDate: Fixture.fourHoursAfterFullHour, dueCount: 12)
        let request = NotificationScheduler.request(for: entry, calendar: calendar)
        #expect(request.identifier == "reminder-3")
        let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)
        #expect(!trigger.repeats)
        #expect(trigger.dateComponents.hour == 13)
        #expect(request.content.body.contains("12"))
    }

    @Test func identifiersAreReminder0To6() {
        #expect(NotificationScheduler.identifiers == (0..<7).map { "reminder-\($0)" })
    }

    // MARK: design system

    @Test func everyStageHasANameSymbolAndGroupColor() {
        for stage in Stage.allCases {
            #expect(!stage.symbolName.isEmpty)
            #expect(String(localized: stage.displayName) != "")
        }
        #expect(Stage.seedling2.symbolName == "leaf")
        #expect(StageGroup.harvested.symbolName == "basket")
    }

    @Test func sessionKindIdsAreDistinct() {
        #expect(SessionKind.lessons.id != SessionKind.reviews.id)
    }
}

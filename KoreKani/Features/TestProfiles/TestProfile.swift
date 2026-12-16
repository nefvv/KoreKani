#if DEBUG
import Foundation

/// A ready-made learner state for the DEBUG menu, `-profile <id>` and `scripts/profile.sh`.
/// The simulation behind each one is `TestProfileSeeder`; the documentation is
/// `docs/TEST_PROFILES.md`. `scripts/profile.sh list` reads the cases below, one per line.
enum TestProfile: String, CaseIterable, Identifiable, Sendable {
    case new
    case firstWeek
    case levelUp
    case waiting
    case steady
    case overloaded
    case comeback
    case level50
    case skipped
    case finished

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .new: LocalizedStringResource("testprofiles.profile.new.title", table: "TestProfiles")
        case .firstWeek: LocalizedStringResource("testprofiles.profile.firstWeek.title", table: "TestProfiles")
        case .levelUp: LocalizedStringResource("testprofiles.profile.levelUp.title", table: "TestProfiles")
        case .waiting: LocalizedStringResource("testprofiles.profile.waiting.title", table: "TestProfiles")
        case .steady: LocalizedStringResource("testprofiles.profile.steady.title", table: "TestProfiles")
        case .overloaded: LocalizedStringResource("testprofiles.profile.overloaded.title", table: "TestProfiles")
        case .comeback: LocalizedStringResource("testprofiles.profile.comeback.title", table: "TestProfiles")
        case .level50: LocalizedStringResource("testprofiles.profile.level50.title", table: "TestProfiles")
        case .skipped: LocalizedStringResource("testprofiles.profile.skipped.title", table: "TestProfiles")
        case .finished: LocalizedStringResource("testprofiles.profile.finished.title", table: "TestProfiles")
        }
    }

    var summary: LocalizedStringResource {
        switch self {
        case .new: LocalizedStringResource("testprofiles.profile.new.summary", table: "TestProfiles")
        case .firstWeek: LocalizedStringResource("testprofiles.profile.firstWeek.summary", table: "TestProfiles")
        case .levelUp: LocalizedStringResource("testprofiles.profile.levelUp.summary", table: "TestProfiles")
        case .waiting: LocalizedStringResource("testprofiles.profile.waiting.summary", table: "TestProfiles")
        case .steady: LocalizedStringResource("testprofiles.profile.steady.summary", table: "TestProfiles")
        case .overloaded: LocalizedStringResource("testprofiles.profile.overloaded.summary", table: "TestProfiles")
        case .comeback: LocalizedStringResource("testprofiles.profile.comeback.summary", table: "TestProfiles")
        case .level50: LocalizedStringResource("testprofiles.profile.level50.summary", table: "TestProfiles")
        case .skipped: LocalizedStringResource("testprofiles.profile.skipped.summary", table: "TestProfiles")
        case .finished: LocalizedStringResource("testprofiles.profile.finished.summary", table: "TestProfiles")
        }
    }
}
#endif

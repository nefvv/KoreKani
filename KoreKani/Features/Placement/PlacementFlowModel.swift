import KoreanCore
import Observation

/// Local state of the placement test flow (R14): intro, the questions, then the result the
/// learner accepts or discards. Applies nothing before "Übernehmen" (R14.5).
@Observable @MainActor
final class PlacementFlowModel {
    enum Screen: Equatable {
        case intro
        case asking
        case result
        /// Left from the intro, or the result was handled: the flow closes.
        case closed
    }

    private let model: AppModel
    private(set) var test: PlacementTest
    private(set) var screen: Screen = .intro

    init(model: AppModel) {
        self.model = model
        test = model.makePlacementTest()
    }

    var question: Question? { test.current }
    var outcome: AnswerOutcome? { test.lastOutcome }
    var progress: Double { screen == .intro ? 0 : test.progress }
    var currentLevel: Int? { test.currentLevel }

    /// The highest passed level; nil when none was passed.
    var lastPassedLevel: Int? { test.passedLevels.last }

    /// The level the learner starts at after accepting (R14.4); nil when every level was passed.
    var startLevel: Int? { test.startLevel }

    /// Words that "Übernehmen" marks as known.
    var wordsToMark: Int { lastPassedLevel.map(model.wordCount(throughLevel:)) ?? 0 }

    func start() {
        guard screen == .intro else { return }
        screen = test.phase == .finished ? .result : .asking
    }

    func submit(_ answer: Answer) -> AnswerOutcome? {
        test.submit(answer)
    }

    /// "Als richtig werten" (R5.11, R14.3), only after a wrong typed answer.
    var canCorrect: Bool { test.canCorrectLast && model.allowCorrection }

    func correct() {
        guard canCorrect else { return }
        test.correctLast()
    }

    func advance() {
        test.advance()
        if test.phase == .finished { screen = .result }
    }

    /// The "X": from the intro the flow just closes; during the test the result of the levels
    /// decided so far is shown (R14.4).
    func end() {
        switch screen {
        case .intro: screen = .closed
        case .asking:
            test.end()
            screen = .result
        case .result, .closed: screen = .closed
        }
    }

    /// "Übernehmen" (R14.5).
    func accept() {
        if let lastPassedLevel { model.markLevelsKnown(through: lastPassedLevel) }
        screen = .closed
    }

    /// "Verwerfen" / "Fertig": nothing changes.
    func discard() {
        screen = .closed
    }
}

/// One direction of asking (requirements, Terms).
public enum Facet: String, Sendable, CaseIterable, Codable {
    /// Korean → German.
    case meaning
    /// German → Korean.
    case recall
}

/// How an answer is given (design §5).
public enum AnswerMode: String, Sendable, CaseIterable, Codable {
    case multipleChoice
    case syllableTiles
    case typingGerman
    case typingKorean

    /// Typed answers are the only ones that can be corrected with "Als richtig werten" (R5.11).
    public var isTyping: Bool {
        self == .typingGerman || self == .typingKorean
    }
}

/// A facet together with the mode it is asked in.
public struct PlannedQuestion: Sendable, Equatable, Hashable {
    public let facet: Facet
    public let mode: AnswerMode

    public init(facet: Facet, mode: AnswerMode) {
        self.facet = facet
        self.mode = mode
    }
}

/// Which facets a review asks at which stage, and how (design §5, R5.3, R10.1).
public enum FacetPlanner {
    /// The lesson quiz asks every item once: Meaning, multiple choice (R4.5), or typed with
    /// "Immer schreiben" (R10.6).
    public static func lessonQuiz(typed: Bool = false) -> PlannedQuestion {
        PlannedQuestion(facet: .meaning, mode: typed ? .typingGerman : .multipleChoice)
    }

    /// | Stage | Meaning         | Recall           |
    /// |-------|-----------------|------------------|
    /// | 1–2   | multiple choice | –                |
    /// | 3     | multiple choice | syllable tiles   |
    /// | 4     | typing (German) | syllable tiles   |
    /// | 5–8   | typing (German) | typing (Korean)¹ |
    ///
    /// ¹ syllable tiles instead when no Korean keyboard is active or `preferTiles` is set.
    ///
    /// With `preferTyping` ("Immer Tastatur", R10.5) every Recall question is typed from stage 3 on,
    /// as long as a Korean keyboard is active; `preferTiles` wins if both are set. With `typeMeaning`
    /// ("Immer schreiben", R10.6) Meaning is typed from stage 1 on.
    ///
    /// Meaning comes first in the result. Stages 0 and 9 (and anything out of range) have no
    /// reviews and return an empty plan.
    public static func plan(
        stage: Int,
        koreanKeyboardAvailable: Bool,
        preferTiles: Bool,
        preferTyping: Bool = false,
        typeMeaning: Bool = false
    ) -> [PlannedQuestion] {
        let earlyMeaning: AnswerMode = typeMeaning ? .typingGerman : .multipleChoice
        let canType = koreanKeyboardAvailable && !preferTiles
        let earlyRecall: AnswerMode = canType && preferTyping ? .typingKorean : .syllableTiles
        let meaning: AnswerMode
        let recall: AnswerMode
        switch stage {
        case 1...2:
            return [PlannedQuestion(facet: .meaning, mode: earlyMeaning)]
        case 3:
            meaning = earlyMeaning
            recall = earlyRecall
        case 4:
            meaning = .typingGerman
            recall = earlyRecall
        case 5...8:
            meaning = .typingGerman
            recall = canType ? .typingKorean : .syllableTiles
        default:
            return []
        }
        return [
            PlannedQuestion(facet: .meaning, mode: meaning),
            PlannedQuestion(facet: .recall, mode: recall),
        ]
    }
}

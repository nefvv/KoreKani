import UIKit

/// Pure keyboard-language rules, shared by `KeyboardDetector` and `AnswerTextField` so they
/// can be tested without UIKit input modes (design §9).
enum KeyboardLanguage {
    /// True when `language` (a `primaryLanguage`, e.g. "ko-KR") is Korean.
    static func isKorean(_ language: String?) -> Bool {
        language?.hasPrefix("ko") == true
    }

    /// True when any of the active keyboard languages is Korean.
    static func containsKorean(_ languages: [String?]) -> Bool {
        languages.contains { isKorean($0) }
    }

    /// The index of the keyboard to use for a facet (design §9): Recall the first Korean one;
    /// Meaning the first one matching `locale`, else the first that is not Korean. `nil` when
    /// nothing fits (the keyboard stays as it is).
    static func preferredIndex(recall: Bool, locale: String, in languages: [String?]) -> Int? {
        if recall {
            return languages.firstIndex { isKorean($0) }
        }
        return languages.firstIndex { $0?.hasPrefix(locale) == true }
            ?? languages.firstIndex { !isKorean($0) && $0 != nil }
    }

    /// Whether a keyboard with `language` fits the facet.
    static func fits(recall: Bool, language: String?) -> Bool {
        recall ? isKorean(language) : !isKorean(language)
    }
}

/// Asks UIKit which keyboards are enabled (R10). Checked when a session is built.
@MainActor final class KeyboardDetector: KeyboardDetecting {
    var isKoreanKeyboardActive: Bool {
        KeyboardLanguage.containsKorean(UITextInputMode.activeInputModes.map(\.primaryLanguage))
    }
}

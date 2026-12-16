import Foundation

// The content format is described in specs/content.md, the model in specs/design.md §2.
// Content is read-only and loaded at launch.

public struct ContentManifest: Codable, Sendable, Equatable {
    public let schemaVersion: Int
    /// Semver, e.g. "0.1.0".
    public let contentVersion: String
    public let defaultLocale: String
    public let locales: [String]
    public let levels: [LevelRef]

    public init(schemaVersion: Int, contentVersion: String, defaultLocale: String, locales: [String], levels: [LevelRef]) {
        self.schemaVersion = schemaVersion
        self.contentVersion = contentVersion
        self.defaultLocale = defaultLocale
        self.locales = locales
        self.levels = levels
    }
}

public struct LevelRef: Codable, Sendable, Equatable {
    public let number: Int
    /// Path relative to the content folder, e.g. "levels/level-01.json".
    public let file: String

    public init(number: Int, file: String) {
        self.number = number
        self.file = file
    }
}

public struct Level: Codable, Sendable, Equatable {
    public let level: Int
    /// Key = locale.
    public let title: [String: String]
    /// In lesson order.
    public let items: [ContentItem]

    public init(level: Int, title: [String: String], items: [ContentItem]) {
        self.level = level
        self.title = title
        self.items = items
    }

    public func title(for locale: String) -> String {
        title[locale] ?? title.sorted { $0.key < $1.key }.first?.value ?? ""
    }
}

public struct ContentItem: Codable, Sendable, Equatable, Identifiable {
    /// Stable forever, e.g. "w.mul". Progress is keyed by it.
    public let id: String
    public let kind: ItemKind
    public let korean: String
    /// Alternative spellings or contractions (아니요 → 아뇨).
    public let acceptedKorean: [String]?
    public let wordClass: WordClass
    /// Key = locale.
    public let meanings: [String: LocalizedMeaning]
    public let examples: [Example]?
    /// Item IDs; reserved for phrases and grammar.
    public let requires: [String]?
    public let tags: [String]?

    public init(
        id: String,
        kind: ItemKind = .word,
        korean: String,
        acceptedKorean: [String]? = nil,
        wordClass: WordClass,
        meanings: [String: LocalizedMeaning],
        examples: [Example]? = nil,
        requires: [String]? = nil,
        tags: [String]? = nil
    ) {
        self.id = id
        self.kind = kind
        self.korean = korean
        self.acceptedKorean = acceptedKorean
        self.wordClass = wordClass
        self.meanings = meanings
        self.examples = examples
        self.requires = requires
        self.tags = tags
    }

    /// All meaning access goes through here (design §2). The loader guarantees that every item
    /// has a meaning for the content's locale, so the fallbacks only matter for hand-built items.
    public func meaning(for locale: String) -> LocalizedMeaning {
        meanings[locale]
            ?? meanings.sorted { $0.key < $1.key }.first?.value
            ?? LocalizedMeaning(primary: "", accepted: [])
    }

    /// The prompt of a Recall question (design §5): `recallHint ?? primary`.
    public func recallPrompt(for locale: String) -> String {
        let meaning = meaning(for: locale)
        return meaning.recallHint ?? meaning.primary
    }
}

public struct LocalizedMeaning: Codable, Sendable, Equatable {
    public let primary: String
    /// The primary is accepted automatically, also when it is not listed here.
    public let accepted: [String]
    /// Close but wrong answers that typo tolerance must not accept.
    public let rejected: [String]?
    /// Prompt shown for Recall questions when another item shares a meaning.
    public let recallHint: String?
    public let note: String?

    public init(primary: String, accepted: [String], rejected: [String]? = nil, recallHint: String? = nil, note: String? = nil) {
        self.primary = primary
        self.accepted = accepted
        self.rejected = rejected
        self.recallHint = recallHint
        self.note = note
    }
}

public struct Example: Codable, Sendable, Equatable {
    public let ko: String
    /// Key = locale.
    public let translation: [String: String]
    /// Word-by-word gloss. Key = locale.
    public let literal: [String: String]?

    public init(ko: String, translation: [String: String], literal: [String: String]? = nil) {
        self.ko = ko
        self.translation = translation
        self.literal = literal
    }
}

public enum ItemKind: String, Codable, Sendable, CaseIterable {
    case word, grammar, phrase
}

public enum WordClass: String, Codable, Sendable, CaseIterable {
    case noun, pronoun, verb, adjective, adverb, number, determiner, expression, particle, ending
}

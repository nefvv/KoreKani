import Foundation

/// One violated content rule.
public struct ContentIssue: Sendable, Equatable, CustomStringConvertible {
    public let rule: ContentValidator.Rule
    public let message: String
    public let level: Int?
    public let itemID: String?

    public init(rule: ContentValidator.Rule, message: String, level: Int? = nil, itemID: String? = nil) {
        self.rule = rule
        self.message = message
        self.level = level
        self.itemID = itemID
    }

    public var description: String {
        var parts = [rule.rawValue]
        if let level { parts.append("level \(level)") }
        if let itemID { parts.append(itemID) }
        return parts.joined(separator: " · ") + ": " + message
    }
}

/// Checks the content against rules V1–V11 of specs/content.md §3.
public enum ContentValidator {
    public enum Rule: String, Sendable, CaseIterable {
        case v1 = "V1", v2 = "V2", v3 = "V3", v4 = "V4", v5 = "V5", v6 = "V6"
        case v7 = "V7", v8 = "V8", v9 = "V9", v10 = "V10", v11 = "V11"
    }

    /// Validates a content folder: V1 including "every file exists" and that every file decodes,
    /// then V2–V11 on what could be loaded. An empty result means the content is valid.
    public static func validate(baseURL: URL) -> [ContentIssue] {
        let manifest: ContentManifest
        do {
            manifest = try decode(ContentManifest.self, path: "manifest.json", baseURL: baseURL)
        } catch {
            return [ContentIssue(rule: .v1, message: describe(error, path: "manifest.json"))]
        }
        var issues = manifestNumberingIssues(manifest)
        var loaded: [Level] = []
        for ref in manifest.levels {
            do {
                let level = try decode(Level.self, path: ref.file, baseURL: baseURL)
                issues += levelNumberIssues(ref: ref, level: level)
                loaded.append(level)
            } catch {
                issues.append(ContentIssue(rule: .v1, message: describe(error, path: ref.file), level: ref.number))
            }
        }
        return sorted(issues + contentIssues(manifest: manifest, levels: loaded))
    }

    /// Validates decoded content: the level numbering part of V1, and V2–V11.
    /// V7 and V8 use meaning keys (design §7.1, `GermanNormalizer.meaningKeys`).
    public static func validate(manifest: ContentManifest, levels: [Level]) -> [ContentIssue] {
        var issues = manifestNumberingIssues(manifest)
        if manifest.levels.count != levels.count {
            issues.append(ContentIssue(
                rule: .v1,
                message: "the manifest lists \(manifest.levels.count) levels but \(levels.count) were given"
            ))
        }
        for (ref, level) in zip(manifest.levels, levels) {
            issues += levelNumberIssues(ref: ref, level: level)
        }
        return sorted(issues + contentIssues(manifest: manifest, levels: levels))
    }

    // MARK: - Loading

    private static func decode<T: Decodable>(_ type: T.Type, path: String, baseURL: URL) throws -> T {
        let url = baseURL.appendingPathComponent(path)
        guard FileManager.default.fileExists(atPath: url.path), let data = try? Data(contentsOf: url) else {
            throw ContentError.fileMissing(path: path)
        }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw ContentError.invalidJSON(path: path, reason: String(describing: error))
        }
    }

    private static func describe(_ error: Error, path: String) -> String {
        switch error {
        case ContentError.invalidJSON(_, let reason): "\(path) cannot be decoded: \(reason)"
        default: "\(path) does not exist"
        }
    }

    // MARK: - V1

    private static func manifestNumberingIssues(_ manifest: ContentManifest) -> [ContentIssue] {
        let numbers = manifest.levels.map(\.number).sorted()
        guard numbers != Array(1..<(numbers.count + 1)) else { return [] }
        return [ContentIssue(
            rule: .v1,
            message: "manifest level numbers must be 1…\(numbers.count) without gaps or duplicates, found \(numbers)"
        )]
    }

    private static func levelNumberIssues(ref: LevelRef, level: Level) -> [ContentIssue] {
        guard level.level != ref.number else { return [] }
        return [ContentIssue(
            rule: .v1,
            message: "\(ref.file) is listed as level \(ref.number) but declares level \(level.level)",
            level: ref.number
        )]
    }

    // MARK: - V2–V11

    /// V2 (content.md §3, plan v2: 30 words at level 1 rising to 52).
    public static let levelSizeRange = 20...60

    private static func contentIssues(manifest: ContentManifest, levels: [Level]) -> [ContentIssue] {
        var issues: [ContentIssue] = []
        for level in levels {
            if !levelSizeRange.contains(level.items.count) {
                issues.append(ContentIssue(
                    rule: .v2,
                    message: "a level needs \(levelSizeRange.lowerBound)–\(levelSizeRange.upperBound) items, this one has \(level.items.count)",
                    level: level.level
                ))
            }
            for item in level.items {
                issues += itemIssues(item, level: level.level, locales: manifest.locales)
            }
        }
        issues += duplicateIDIssues(levels)
        issues += overlapIssues(levels, locales: manifest.locales)
        issues += homonymIssues(levels)
        return sorted(issues, levels: levels)
    }

    private static func itemIssues(_ item: ContentItem, level: Int, locales: [String]) -> [ContentIssue] {
        var issues: [ContentIssue] = []
        func add(_ rule: Rule, _ message: String) {
            issues.append(ContentIssue(rule: rule, message: message, level: level, itemID: item.id))
        }

        if item.id.range(of: "^w\\.[a-z]+(-[0-9]+)?$", options: .regularExpression) == nil {
            add(.v3, "id \"\(item.id)\" must look like w.name or w.name-2 (lowercase a–z only)")
        }
        if !Hangul.isHangulSyllablesAndSpaces(item.korean) {
            add(.v4, "korean \"\(item.korean)\" must be non-empty NFC Hangul syllables and spaces only")
        }
        for alternative in item.acceptedKorean ?? [] where !Hangul.isHangulSyllablesAndSpaces(alternative) {
            add(.v4, "acceptedKorean \"\(alternative)\" must be non-empty NFC Hangul syllables and spaces only")
        }
        if item.kind != .word {
            add(.v10, "kind is \"\(item.kind.rawValue)\" but only \"word\" is allowed in v1")
        }
        if let requires = item.requires, !requires.isEmpty {
            add(.v10, "requires must be empty or missing in v1")
        }
        for locale in locales {
            guard let meaning = item.meanings[locale] else {
                add(.v5, "missing meaning for locale \"\(locale)\"")
                continue
            }
            if meaning.primary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                add(.v6, "[\(locale)] primary is empty")
            }
            if meaning.accepted.isEmpty {
                add(.v6, "[\(locale)] accepted is empty")
            }
            var seen = Set<String>()
            for entry in meaning.accepted where !seen.insert(GermanNormalizer.normalize(entry)).inserted {
                add(.v6, "[\(locale)] accepted \"\(entry)\" duplicates another entry after normalization")
            }
            let keys = GermanNormalizer.meaningKeys(item, locale: locale)
            for entry in meaning.rejected ?? [] where keys.contains(GermanNormalizer.normalize(entry)) {
                add(.v8, "[\(locale)] rejected \"\(entry)\" is one of the item's own meaning keys")
            }
        }
        for example in item.examples ?? [] {
            for locale in locales where example.translation[locale] == nil {
                add(.v9, "example \"\(example.ko)\" has no translation for locale \"\(locale)\"")
            }
        }
        return issues
    }

    private static func duplicateIDIssues(_ levels: [Level]) -> [ContentIssue] {
        var seen = Set<String>()
        var issues: [ContentIssue] = []
        for level in levels {
            for item in level.items where !seen.insert(item.id).inserted {
                issues.append(ContentIssue(
                    rule: .v3, message: "id \"\(item.id)\" is used more than once",
                    level: level.level, itemID: item.id
                ))
            }
        }
        return issues
    }

    private static func overlapIssues(_ levels: [Level], locales: [String]) -> [ContentIssue] {
        let entries = levels.flatMap { level in level.items.map { (level: level.level, item: $0) } }
        var issues: [ContentIssue] = []
        for locale in locales {
            let candidates = entries.filter { $0.item.meanings[locale] != nil }
            // Index by meaning key so only items that share a key are compared (5000 words would
            // otherwise mean 25 million pairs).
            let keys = candidates.map { GermanNormalizer.meaningKeys($0.item, locale: locale) }
            var byKey: [String: [Int]] = [:]
            for (index, itemKeys) in keys.enumerated() {
                for key in itemKeys { byKey[key, default: []].append(index) }
            }
            for (index, entry) in candidates.enumerated() {
                let others = Set(keys[index].flatMap { byKey[$0] ?? [] }).subtracting([index]).sorted()
                guard !others.isEmpty else { continue }
                let hint = entry.item.meanings[locale]?.recallHint
                var reason: String?
                if hint == nil {
                    reason = "shares a meaning with \(candidates[others[0]].item.id) but has no recallHint"
                } else if let same = others.first(where: { candidates[$0].item.meanings[locale]?.recallHint == hint }) {
                    reason = "has the same recallHint as \(candidates[same].item.id), which shares a meaning with it"
                }
                if let reason {
                    issues.append(ContentIssue(
                        rule: .v7, message: "[\(locale)] \(reason)", level: entry.level, itemID: entry.item.id
                    ))
                }
            }
        }
        return issues
    }

    private static func homonymIssues(_ levels: [Level]) -> [ContentIssue] {
        var groups: [String: [(level: Int, item: ContentItem)]] = [:]
        for level in levels {
            for item in level.items {
                groups[KoreanAnswerChecker.normalize(item.korean), default: []].append((level.level, item))
            }
        }
        var issues: [ContentIssue] = []
        for group in groups.values where group.count > 1 {
            let unsuffixed = group.filter { $0.item.id.range(of: "-[0-9]+$", options: .regularExpression) == nil }
            for entry in unsuffixed.dropFirst() {
                issues.append(ContentIssue(
                    rule: .v11,
                    message: "korean \"\(entry.item.korean)\" appears on several items; homonyms need an id suffix like -2",
                    level: entry.level, itemID: entry.item.id
                ))
            }
        }
        return issues
    }

    // MARK: - Ordering

    private static let ruleOrder = Rule.allCases

    /// By rule, then level, then item position (position in the given levels; unknown items last).
    private static func sorted(_ issues: [ContentIssue], levels: [Level] = []) -> [ContentIssue] {
        var position: [String: Int] = [:]
        for (index, item) in levels.flatMap(\.items).enumerated() where position[item.id] == nil {
            position[item.id] = index
        }
        func key(_ issue: ContentIssue) -> (Int, Int, Int) {
            (ruleOrder.firstIndex(of: issue.rule) ?? 0, issue.level ?? 0, issue.itemID.flatMap { position[$0] } ?? Int.max)
        }
        return issues.enumerated().sorted { a, b in
            let (ka, kb) = (key(a.element), key(b.element))
            return ka != kb ? ka < kb : a.offset < b.offset
        }.map(\.element)
    }
}

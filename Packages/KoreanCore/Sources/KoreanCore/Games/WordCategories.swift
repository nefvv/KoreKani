import Foundation

/// The topics of the sorting game (R31.7).
public enum WordCategory: String, Sendable, CaseIterable, Identifiable {
    case animals, food, household, clothing, body, places, nature, time, family, jobs, school, transport, feelings, leisure

    public var id: String { rawValue }
}

/// Which words clearly belong to which topic: `content/categories.json`, `{"animals": ["w.gae", …], …}`.
/// Words that fit no topic, or more than one, are left out.
public struct WordCategories: Sendable, Equatable {
    public let categoryOfItem: [String: WordCategory]

    public init(categoryOfItem: [String: WordCategory]) {
        self.categoryOfItem = categoryOfItem
    }

    public static func load(baseURL: URL = ContentLoader.bundledBaseURL) throws -> WordCategories {
        let data = try Data(contentsOf: baseURL.appendingPathComponent("categories.json"))
        let lists = try JSONDecoder().decode([String: [String]].self, from: data)
        var categories: [String: WordCategory] = [:]
        for (name, ids) in lists {
            guard let category = WordCategory(rawValue: name) else { continue }
            for id in ids { categories[id] = category }
        }
        return WordCategories(categoryOfItem: categories)
    }
}

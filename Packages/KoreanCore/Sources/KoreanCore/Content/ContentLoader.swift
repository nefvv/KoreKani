import Foundation

public enum ContentError: Error, Equatable, Sendable {
    /// The manifest or a level file listed in it does not exist. `path` is relative to the content folder.
    case fileMissing(path: String)
    /// A file exists but is not valid JSON for its model.
    case invalidJSON(path: String, reason: String)
    /// An item has no meaning for the resolved locale.
    case missingMeaning(itemID: String, locale: String)
}

/// Loads the bundled JSON content (design §2).
public enum ContentLoader {
    /// The content folder inside the package's resource bundle. The app and the package tests
    /// both read the content from here, so `swift test` validates the very files that ship.
    public static var bundledBaseURL: URL {
        Bundle.module.url(forResource: "content", withExtension: nil)
            ?? Bundle.module.bundleURL.appendingPathComponent("content", isDirectory: true)
    }

    /// Loads `manifest.json` and every level file it lists from `baseURL`.
    ///
    /// - Parameters:
    ///   - baseURL: the content folder. Tests pass fixture folders here.
    ///   - preferredLanguages: device languages in order of preference, used for the locale
    ///     resolution of design §2 (`Content.resolveLocale`).
    /// - Throws: `ContentError`.
    public static func load(baseURL: URL, preferredLanguages: [String] = Locale.preferredLanguages) throws -> Content {
        let manifest = try decode(ContentManifest.self, path: "manifest.json", baseURL: baseURL)
        let locale = Content.resolveLocale(preferredLanguages: preferredLanguages, manifest: manifest)
        let levels = try manifest.levels.map { try decode(Level.self, path: $0.file, baseURL: baseURL) }
        for item in levels.flatMap(\.items) where item.meanings[locale] == nil {
            throw ContentError.missingMeaning(itemID: item.id, locale: locale)
        }
        return Content(manifest: manifest, levels: levels, locale: locale)
    }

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

    /// Loads the content that ships with the package.
    public static func loadBundled(preferredLanguages: [String] = Locale.preferredLanguages) throws -> Content {
        try load(baseURL: bundledBaseURL, preferredLanguages: preferredLanguages)
    }
}

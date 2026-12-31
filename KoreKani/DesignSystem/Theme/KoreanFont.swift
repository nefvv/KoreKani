import SwiftUI
import UIKit
import CoreText

/// The Korean font choice (R22.4). The raw value is stored in `settings.koreanFont`.
enum KoreanFont: String, CaseIterable, Sendable, Identifiable {
    case standard, myeongjo, jua, doHyeon, blackHanSans
    case gowunDodum, dongle, gaegu, nanumPen, singleDay, yeonSung, eastSeaDokdo

    var id: String { rawValue }

    /// "Standard", "Myeongjo", "Rund", "Schild", "Kräftig", "Sanft", "Knubbelig", "Schulheft", "Handschrift", "Herzchen",
    /// "Ladenschild", "Pinsel".
    var displayName: LocalizedStringResource {
        switch self {
        case .standard: LocalizedStringResource("common.koreanfont.standard")
        case .myeongjo: LocalizedStringResource("common.koreanfont.myeongjo")
        case .jua: LocalizedStringResource("common.koreanfont.jua")
        case .doHyeon: LocalizedStringResource("common.koreanfont.dohyeon")
        case .blackHanSans: LocalizedStringResource("common.koreanfont.blackhansans")
        case .gowunDodum: LocalizedStringResource("common.koreanfont.gowundodum")
        case .dongle: LocalizedStringResource("common.koreanfont.dongle")
        case .gaegu: LocalizedStringResource("common.koreanfont.gaegu")
        case .nanumPen: LocalizedStringResource("common.koreanfont.nanumpen")
        case .singleDay: LocalizedStringResource("common.koreanfont.singleday")
        case .yeonSung: LocalizedStringResource("common.koreanfont.yeonsung")
        case .eastSeaDokdo: LocalizedStringResource("common.koreanfont.eastseadokdo")
        }
    }

    /// PostScript name of the regular face; nil for the system font.
    var postScriptName: String? {
        switch self {
        case .standard: nil
        case .myeongjo: "NanumMyeongjo"
        case .jua: "Jua-Regular"
        case .doHyeon: "DoHyeon-Regular"
        case .blackHanSans: "BlackHanSans-Regular"
        case .gowunDodum: "GowunDodum-Regular"
        case .dongle: "Dongle-Regular"
        case .gaegu: "Gaegu-Bold"
        case .nanumPen: "NanumPen-Regular"
        case .singleDay: "SingleDay-Regular"
        case .yeonSung: "YeonSung-Regular"
        case .eastSeaDokdo: "EastSeaDokdo-Regular"
        }
    }

    /// The face for a weight: Myeongjo has a bold face, the others have one weight.
    func postScriptName(for weight: Font.Weight) -> String? {
        if self == .myeongjo, [.semibold, .bold, .heavy, .black].contains(weight) { return "NanumMyeongjoBold" }
        return postScriptName
    }

    /// Some fonts draw their letters small inside the line; this makes all of them about equally big.
    private var scale: CGFloat {
        switch self {
        case .dongle, .eastSeaDokdo: 1.3
        case .nanumPen: 1.22
        case .singleDay, .yeonSung: 1.1
        default: 1
        }
    }

    /// A font of `size` points. `size` is already scaled by the caller's `@ScaledMetric`, so the
    /// custom fonts are fixed-size. Falls back to the system font when the font is not registered
    /// (R22.6).
    func font(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        guard let name = postScriptName(for: weight), FontRegistry.isAvailable(name) else {
            return .system(size: size, weight: weight)
        }
        return .custom(name, fixedSize: size * scale)
    }

    /// Family name for the licence list (a proper name, not translated); nil for the system font.
    var familyName: String? {
        switch self {
        case .standard: nil
        case .myeongjo: "Nanum Myeongjo"
        case .jua: "Jua"
        case .doHyeon: "Do Hyeon"
        case .blackHanSans: "Black Han Sans"
        case .gowunDodum: "Gowun Dodum"
        case .dongle: "Dongle"
        case .gaegu: "Gaegu"
        case .nanumPen: "Nanum Pen Script"
        case .singleDay: "Single Day"
        case .yeonSung: "BM Yeonsung"
        case .eastSeaDokdo: "East Sea Dokdo"
        }
    }

    /// Bundle resource name (without `.txt`) of the OFL licence text; nil for the system font.
    var licenseResourceName: String? {
        switch self {
        case .standard: nil
        case .myeongjo: "OFL-NanumMyeongjo"
        case .jua: "OFL-Jua"
        case .doHyeon: "OFL-DoHyeon"
        case .blackHanSans: "OFL-BlackHanSans"
        case .gowunDodum: "OFL-GowunDodum"
        case .dongle: "OFL-Dongle"
        case .gaegu: "OFL-Gaegu"
        case .nanumPen: "OFL-NanumPen"
        case .singleDay: "OFL-SingleDay"
        case .yeonSung: "OFL-YeonSung"
        case .eastSeaDokdo: "OFL-EastSeaDokdo"
        }
    }

    /// The licence text from the bundle; nil when the file is missing.
    var licenseText: String? {
        guard let name = licenseResourceName else { return nil }
        let bundle = Bundle.main
        let url = bundle.url(forResource: name, withExtension: "txt")
            ?? bundle.url(forResource: name, withExtension: "txt", subdirectory: "Fonts")
        return url.flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    }
}

/// Registers the bundled `.ttf` files for this process, so no `UIAppFonts` entry is needed.
enum FontRegistry {
    /// The bundled faces that can be loaded. Registers the files on first use (lazily, so Standard
    /// users never pay for it and previews get the fonts too) and asks UIKit once per name.
    private static let available: Set<String> = {
        registerBundledFonts()
        let names = KoreanFont.allCases.flatMap { [$0.postScriptName, $0.postScriptName(for: .bold)] }
        return Set(names.compactMap { $0 }.filter { UIFont(name: $0, size: 12) != nil })
    }()

    static func isAvailable(_ postScriptName: String) -> Bool {
        available.contains(postScriptName)
    }

    /// Safe to call more than once (already registered fonts are ignored). Returns the number of
    /// font files found.
    @discardableResult
    static func registerBundledFonts(bundle: Bundle = .main) -> Int {
        var urls = bundle.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        urls += bundle.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts") ?? []
        for url in Set(urls) {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        return Set(urls).count
    }
}

extension View {
    /// Applies a Korean font from `KoreanFont.font(size:weight:)`. The trailing `.fontDesign(nil)` is
    /// required: a design's Latin style (`.fontDesign` at the root, even `.default`) otherwise makes
    /// SwiftUI replace a bundled font with the system font.
    func hangulFont(_ font: Font) -> some View {
        self.font(font).fontDesign(nil)
    }
}

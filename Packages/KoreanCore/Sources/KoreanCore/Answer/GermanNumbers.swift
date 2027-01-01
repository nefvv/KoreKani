import Foundation

/// Numbers written as digits in a German answer (R6.8): "6" counts like "sechs", "3 Tage" like
/// "drei Tage", "1." like "erste".
public enum GermanNumbers {
    /// The readings of `text` with its digits written out, for an exact comparison with the accepted
    /// answers. Empty when it has no digits, or a number this does not cover (a million and more that is
    /// not a round million).
    public static func spelledOut(_ text: String) -> [String] {
        // "10.000" and "10 000" are one number; the dot of "1." makes an ordinal.
        let joined = text.replacingOccurrences(of: #"(?<=\d)[. ](?=\d{3}(\D|$))"#, with: "", options: .regularExpression)
        guard joined.contains(where: isDigit) else { return [] }
        var readings: [String] = []
        for form in Form.allCases {
            guard let reading = replaceNumbers(in: joined, form: form), !readings.contains(reading) else { continue }
            readings.append(reading)
        }
        return readings
    }

    /// The number words in a normalized answer, so a typo tolerance never turns "zwei" into "drei".
    /// "ein" is left out: it is an article, too.
    static func numberWords(in normalized: String) -> Set<String> {
        Set(normalized.split(separator: " ").map(String.init).filter { words.contains($0) || $0.contains(where: isDigit) })
    }

    // MARK: - Words

    /// The endings a number can take: 1 as "eins", "ein", "eine"; 1. as "erste", "erster", …
    private enum Form: CaseIterable {
        case eins, ein, eine, erste, erster, erstes, ersten

        var cardinalOne: String? {
            switch self {
            case .eins: "eins"
            case .ein: "ein"
            case .eine: "eine"
            default: nil
            }
        }

        var ordinalEnding: String {
            switch self {
            case .erster: "er"
            case .erstes: "es"
            case .ersten: "en"
            default: "e"
            }
        }
    }

    private static func isDigit(_ character: Character) -> Bool { ("0"..."9").contains(character) }

    private static func replaceNumbers(in text: String, form: Form) -> String? {
        var result = ""
        var rest = Substring(text)
        while let character = rest.first {
            guard isDigit(character) else {
                result.append(character)
                rest.removeFirst()
                continue
            }
            let digits = rest.prefix(while: isDigit)
            rest = rest.dropFirst(digits.count)
            let isOrdinal = rest.first == "." && form.cardinalOne == nil
            if isOrdinal { rest.removeFirst() }
            // Digits glued to a letter ("6x") are no number; an ordinal form needs its dot.
            guard let number = Int(digits), !(rest.first?.isLetter ?? false), !(result.last?.isLetter ?? false),
                  form.cardinalOne != nil || isOrdinal,
                  let word = isOrdinal ? ordinal(number, ending: form.ordinalEnding) : cardinal(number, one: form.cardinalOne ?? "eins")
            else { return nil }
            result += word
        }
        return result
    }

    private static let small = [
        "null", "eins", "zwei", "drei", "vier", "fünf", "sechs", "sieben", "acht", "neun", "zehn", "elf", "zwölf",
        "dreizehn", "vierzehn", "fünfzehn", "sechzehn", "siebzehn", "achtzehn", "neunzehn",
    ]
    private static let tens = ["", "", "zwanzig", "dreißig", "vierzig", "fünfzig", "sechzig", "siebzig", "achtzig", "neunzig"]

    /// 1 → "eins", 21 → "einundzwanzig", 100 → "hundert", 10000 → "zehntausend", 2000000 → "zwei Millionen".
    static func cardinal(_ number: Int, one: String = "eins") -> String? {
        switch number {
        case 1: return one
        case 0..<20: return small[number]
        case 20..<100:
            let unit = number % 10
            return (unit == 0 ? "" : (unit == 1 ? "ein" : small[unit]) + "und") + tens[number / 10]
        case 100..<1000:
            let rest = number % 100
            return (number < 200 ? "" : small[number / 100]) + "hundert" + (rest == 0 ? "" : cardinal(rest) ?? "")
        case 1000..<1_000_000:
            let thousands = number / 1000, rest = number % 1000
            // 21000 is "einundzwanzigtausend", 101000 "hunderteintausend".
            let front = thousands == 1 ? "" : cardinal(thousands, one: "ein") ?? ""
            let whole = front.hasSuffix("eins") ? String(front.dropLast()) : front
            return whole + "tausend" + (rest == 0 ? "" : cardinal(rest) ?? "")
        case 1_000_000: return "eine Million"
        case 2_000_000..<1_000_000_000 where number % 1_000_000 == 0:
            return cardinal(number / 1_000_000).map { $0 + " Millionen" }
        default: return nil
        }
    }

    private static func ordinal(_ number: Int, ending: String) -> String? {
        let stem: String
        switch number {
        case 1: stem = "erst"
        case 3: stem = "dritt"
        case 7: stem = "siebt"
        case 8: stem = "acht"
        case 2..<20: stem = small[number] + "t"
        case 20...100: stem = (cardinal(number) ?? "") + "st"
        default: return nil
        }
        return stem + ending
    }

    /// Normalized words for 0 and 2–100, the hundreds and thousands of the word list.
    private static let words: Set<String> = Set(
        ([0] + Array(2...100) + [1000, 10000]).compactMap { cardinal($0).map(GermanNormalizer.normalize) }
    )
}

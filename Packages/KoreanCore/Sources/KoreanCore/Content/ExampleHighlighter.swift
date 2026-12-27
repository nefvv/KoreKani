import Foundation

/// Finds a word inside one of its example sentences, so it can be shown in bold (R5.13).
///
/// Nouns appear unchanged with a particle behind them (학교에): only the word itself is marked.
/// Verbs and adjectives are inflected (놀라다 → 놀랐어요), so their stem is compared letter by letter
/// (jamo), with the regular vowel contractions and the common irregular stems, and the whole
/// inflected form up to the next space is marked.
public enum ExampleHighlighter {
    /// The part of `sentence` that shows `word`; nil when it cannot be found with confidence.
    public static func range(of word: String, in sentence: String) -> Range<String.Index>? {
        let word = word.trimmingCharacters(in: CharacterSet(charactersIn: "~- "))
        guard !word.isEmpty else { return nil }
        let starts = wordStarts(in: sentence)

        // The unchanged word at the start of a sentence word, else (two syllables or more) inside one.
        for start in starts where sentence[start...].hasPrefix(word) {
            let end = sentence.index(start, offsetBy: word.count)
            // One syllable is a common beginning of other words: only with a particle or alone.
            if word.count > 1 || isWordOrParticle(sentence, from: end) { return start..<end }
        }
        if word.count > 1, let inside = sentence.range(of: word) { return inside }

        // One syllable inside a compound (쪽 in 이쪽으로): only when there is no second candidate.
        if word.count == 1 {
            let places = sentence.indices.filter { String(sentence[$0]) == word }
            return places.count == 1 ? places[0]..<sentence.index(after: places[0]) : nil
        }

        guard word.hasSuffix("다") else { return nil }
        let forms = stemForms(String(word.dropLast()))
        // The predicate stands at the end of a Korean sentence: the last match is the safest.
        for start in starts.reversed() {
            if let end = inflectedEnd(in: sentence, from: start, forms: forms) { return start..<end }
        }
        // "공부하다" in "공부를 해요": the noun in front of 하다/되다 is still the word.
        for ending in ["하다", "되다"] where word.hasSuffix(ending) && word.count > 3 {
            return range(of: String(word.dropLast(2)), in: sentence)
        }
        return nil
    }

    // MARK: - Sentence

    private static func wordStarts(in sentence: String) -> [String.Index] {
        sentence.indices.filter { index in
            guard isHangul(sentence[index]) else { return false }
            return index == sentence.startIndex || !isHangul(sentence[sentence.index(before: index)])
        }
    }

    private static func isHangul(_ character: Character) -> Bool {
        character.unicodeScalars.allSatisfy { (0xAC00...0xD7A3).contains($0.value) }
    }

    private static let particles: Set<String> = [
        "", "은", "는", "이", "가", "을", "를", "에", "의", "도", "만", "과", "와", "로", "으로", "에서", "에게", "한테",
        "께", "께서", "까지", "부터", "보다", "처럼", "마다", "이나", "나", "이랑", "랑", "하고", "이고", "고", "예요",
        "이에요", "이야", "야", "입니다", "이다", "들", "들이", "들은", "들을", "에는", "에도", "에만", "으로는", "이었어요", "였어요",
    ]

    private static func isWordOrParticle(_ sentence: String, from index: String.Index) -> Bool {
        particles.contains(String(sentence[index...].prefix(while: isHangul)))
    }

    // MARK: - Stems

    /// The letters of a syllable: initial, vowel, final (0 = none), numbered as in Unicode.
    private struct Syllable: Equatable {
        var initial: Int
        var vowel: Int
        var final: Int

        init(_ initial: Int, _ vowel: Int, _ final: Int = 0) {
            self.initial = initial
            self.vowel = vowel
            self.final = final
        }

        init?(_ character: Character) {
            guard let scalar = character.unicodeScalars.first, (0xAC00...0xD7A3).contains(scalar.value) else { return nil }
            let code = Int(scalar.value) - 0xAC00
            self.init(code / 588, code % 588 / 28, code % 28)
        }
    }

    /// One way the stem can look: fixed syllables, then a last one that may take any final
    /// (놀라 → 놀랐) when `isOpen`.
    private struct Form {
        var head: String
        var last: Syllable
        var isOpen: Bool
    }

    private enum Vowel {
        static let a = 0, ae = 1, yae = 3, eo = 4, e = 5, yeo = 6, o = 8, wa = 9, wae = 10, oe = 11, u = 13, wo = 14, eu = 18, i = 20
    }

    private enum Final {
        static let none = 0, d = 7, l = 8, b = 17, s = 19, h = 27
    }

    private static func stemForms(_ stem: String) -> [Form] {
        guard let lastCharacter = stem.last, let last = Syllable(lastCharacter) else { return [] }
        let head = String(stem.dropLast())
        func open(_ vowel: Int) -> Form { Form(head: head, last: Syllable(last.initial, vowel), isOpen: true) }
        func closed(_ final: Int) -> Form { Form(head: head, last: Syllable(last.initial, last.vowel, final), isOpen: false) }

        var forms = [Form(head: head, last: last, isOpen: last.final == Final.none)]
        switch last.final {
        case Final.none:
            switch last.vowel {
            case Vowel.a where lastCharacter == "하": forms.append(open(Vowel.ae))
            case Vowel.i:
                forms.append(open(Vowel.yeo))
                // The honorific 계시다 → 계세요.
                if lastCharacter == "시" { forms.append(open(Vowel.e)) }
            case Vowel.o: forms.append(open(Vowel.wa))
            case Vowel.u: forms += [open(Vowel.wo), open(Vowel.eo)]
            case Vowel.oe: forms.append(open(Vowel.wae))
            case Vowel.eu:
                forms += [open(Vowel.eo), open(Vowel.a)]
                // 모르다 → 몰라요: the ㄹ moves to the syllable in front.
                if lastCharacter == "르", let previous = head.last.flatMap({ Syllable($0) }), previous.final == Final.none {
                    let moved = Syllable(previous.initial, previous.vowel, Final.l)
                    forms.append(Form(head: String(head.dropLast()), last: moved, isOpen: false))
                }
            default: break
            }
        // 돕다 → 도와요, 듣다 → 들어요, 낫다 → 나아요, 알다 → 아는 / 압니다, 그렇다 → 그래요 / 그런.
        case Final.b: forms.append(closed(Final.none))
        case Final.d: forms.append(closed(Final.l))
        case Final.s: forms.append(closed(Final.none))
        case Final.l: forms.append(open(last.vowel))
        case Final.h: forms += [open(last.vowel), open(Vowel.ae), open(Vowel.yae)]
        default: break
        }
        return forms
    }

    /// The end of the inflected word when the sentence shows one of `forms` at `start`.
    private static func inflectedEnd(in sentence: String, from start: String.Index, forms: [Form]) -> String.Index? {
        for form in forms where sentence[start...].hasPrefix(form.head) {
            let index = sentence.index(start, offsetBy: form.head.count)
            guard index < sentence.endIndex, let found = Syllable(sentence[index]),
                  found.initial == form.last.initial, found.vowel == form.last.vowel,
                  form.isOpen || found.final == form.last.final
            else { continue }
            return sentence[index...].firstIndex { !isHangul($0) } ?? sentence.endIndex
        }
        return nil
    }
}

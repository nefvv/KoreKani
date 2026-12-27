import Foundation
import Testing
@testable import KoreanCore

/// R5.13: finding the word inside its example sentence.
@Suite("ExampleHighlighterTests")
struct ExampleHighlighterTests {
    private func marked(_ word: String, _ sentence: String) -> String? {
        ExampleHighlighter.range(of: word, in: sentence).map { String(sentence[$0]) }
    }

    @Test(arguments: [
        // Nouns: only the word, not its particle.
        ("학교", "저는 학교에 가요.", "학교"), ("예", "예, 맞아요.", "예"), ("물", "물을 마셔요.", "물"),
        ("쪽", "이쪽으로 오세요.", "쪽"), ("안녕하세요", "안녕하세요? 저는 민수예요.", "안녕하세요"),
        // Verbs and adjectives: the whole inflected form, without punctuation.
        ("놀라다", "정말 놀랐어요.", "놀랐어요"), ("마시다", "물을 마셔요.", "마셔요"), ("하다", "한국어를 해요.", "해요"),
        ("춥다", "오늘은 추워요!", "추워요"), ("듣다", "음악을 들어요.", "들어요"), ("모르다", "저는 몰라요.", "몰라요"),
        ("크다", "집이 커요.", "커요"), ("오다", "친구가 왔어요.", "왔어요"), ("그렇다", "정말 그래요?", "그래요"),
        ("계시다", "선생님은 집에 계세요.", "계세요"), ("하얗다", "눈이 하얘요.", "하얘요"),
        ("공부하다", "한국어 공부를 해요.", "공부"),
    ])
    func marksTheWord(word: String, sentence: String, expected: String) {
        #expect(marked(word, sentence) == expected)
    }

    @Test func unknownOrAmbiguousWordsStayUnmarked() {
        #expect(marked("사과", "저는 학교에 가요.") == nil)
        #expect(marked("", "저는 학교에 가요.") == nil)
        #expect(marked("시", "시시한 도시예요.") == nil)
    }

    /// Nearly every sentence of the shipped content must show its word.
    @Test func coversTheShippedContent() throws {
        let content = try ContentLoader.loadBundled(preferredLanguages: ["de"])
        let pairs = content.allItems.compactMap { item in item.examples?.first.map { (item.korean, $0.ko) } }
        let missing = pairs.filter { ExampleHighlighter.range(of: $0.0, in: $0.1) == nil }
        #expect(pairs.count > 5_000)
        #expect(missing.count <= 10, "not found: \(missing.map(\.0))")
    }
}

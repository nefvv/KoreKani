import Testing
@testable import KoreanCore

/// R25.3: which words sound the same.
@Suite struct KoreanSoundTests {
    @Test(arguments: [
        ("낮", "낫"), ("낮", "낯"), ("빗", "빛"), ("입", "잎"), ("개", "게"), ("왜", "외"),
        ("같이", "가치"), ("반드시", "반듯이"), ("걸음", "거름"), ("시키다", "식히다"), ("붙이다", "부치다"),
        ("맞히다", "마치다"), ("닫히다", "다치다"), ("좋아", "조아"), ("많이", "마니"), ("좋다", "조타"),
        ("학년", "항년"), ("신라", "실라"), ("독립", "동닙"), ("학교", "학꾜"), ("시계", "시게"), ("회의", "회이"),
        ("없어", "업써"), ("읽어", "일거"), ("사과", "사과"),
    ])
    func soundsTheSame(a: String, b: String) {
        #expect(KoreanSound.key(a) == KoreanSound.key(b))
    }

    @Test(arguments: [
        ("물", "불"), ("방", "빵"), ("자다", "차다"), ("달", "탈"), ("강", "간"), ("어머니", "아버지"),
        ("의사", "이사"), ("눈", "는"), ("좋다", "졸다"), ("영어", "여어"),
    ])
    func soundsDifferent(a: String, b: String) {
        #expect(KoreanSound.key(a) != KoreanSound.key(b))
    }

    @Test func findsTheSoundAlikesOfAList() {
        let items = [("w.day", "낮"), ("w.sickle", "낫"), ("w.water", "물")].map { TestSupport.word($0.0, $0.1, $0.0) }
        #expect(KoreanSound.soundAlikes(in: items) == ["w.day", "w.sickle"])
    }

    /// The words left out must stay a small part of the content.
    @Test func mostShippedWordsCanBeHeard() throws {
        let items = try TestSupport.bundledContent().allItems
        let alike = KoreanSound.soundAlikes(in: items)
        #expect(alike.count < items.count / 8)
    }
}

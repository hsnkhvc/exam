import XCTest
@testable import VocabCore

final class TextProcessingTests: XCTestCase {
    func testLemmas() { // T-01
        let known: Set<String> = ["reduction", "study", "increase"]
        XCTAssertEqual(Lemmatizer.lemma(for: "reductions", known: known), "reduction")
        XCTAssertEqual(Lemmatizer.lemma(for: "studies", known: known), "study")
        XCTAssertEqual(Lemmatizer.lemma(for: "increasing", known: known), "increase")
        // Liste dışı kelimelerde kural tabanlı tahmin
        XCTAssertEqual(Lemmatizer.lemma(for: "increasing", known: []), "increase")
        XCTAssertEqual(Lemmatizer.lemma(for: "studies", known: []), "study")
        XCTAssertEqual(Lemmatizer.lemma(for: "measured", known: []), "measure")
        XCTAssertEqual(Lemmatizer.lemma(for: "developed", known: []), "develop")
        XCTAssertEqual(Lemmatizer.lemma(for: "stopped", known: []), "stop")
        XCTAssertEqual(Lemmatizer.lemma(for: "analysis", known: []), "analysis")
    }

    func testHyphenatedLineBreak() { // T-02
        let text = TextProcessing.joinLines(["a significant drop in cardio-", "vascular risk was seen"])
        XCTAssertTrue(text.contains("cardiovascular"))
        XCTAssertTrue(TextProcessing.tokens(from: text).contains { $0.text == "cardiovascular" })
        // Kelime içi tire korunur
        XCTAssertTrue(TextProcessing.joinLines(["a long-term", "effect"]).contains("long-term effect"))
    }

    func testProperNounsAndAbbreviations() { // T-04
        let tokens = TextProcessing.tokens(from: "The WHO report, funded by Pfizer, was published. Results were clear.")
        XCTAssertEqual(tokens.first { $0.text == "WHO" }?.isProperNounLike, true)
        XCTAssertEqual(tokens.first { $0.text == "Pfizer" }?.isProperNounLike, true)
        XCTAssertEqual(tokens.first { $0.text == "results" }?.isProperNounLike, false, "cümle başı büyük harf özel ad sayılmaz")
        XCTAssertEqual(tokens.first { $0.text == "the" }?.isProperNounLike, false)
    }

    func testTurkishTextRejected() { // T-05
        XCTAssertFalse(TextProcessing.looksEnglish("Bu çalışmada düzenli egzersizin kalp sağlığı üzerindeki etkisi ve önemi incelenmiştir."))
        XCTAssertTrue(TextProcessing.looksEnglish("The effects of regular exercise on cardiovascular health are well known."))
        XCTAssertFalse(TextProcessing.looksEnglish("   "))
    }

    func testTokensAreUnique() {
        let tokens = TextProcessing.tokens(from: "risk risk Risk factors")
        XCTAssertEqual(tokens.map(\.text), ["risk", "factors"])
    }

    func testHighlighter() { // FR-04
        let s = "High blood pressure increases cardiovascular risk; the risk is real."
        let m = Highlighter.matches(in: s, targets: [TargetWord(wordID: "bp", form: "blood pressure"),
                                                     TargetWord(wordID: "r", form: "risk"),
                                                     TargetWord(wordID: "p", form: "pressure")])
        XCTAssertEqual(m.map(\.wordID), ["bp", "r", "r"])
        XCTAssertEqual(String(s[m[0].range]), "blood pressure")
    }

    func testOtherWordsSkipTargets() {
        let s = "High blood pressure raises the WHO estimate of children's risk, as Pfizer's long-term data show."
        let targets = [TargetWord(wordID: "bp", form: "blood pressure"), TargetWord(wordID: "r", form: "risk")]
        let spans = Highlighter.otherWords(in: s, excluding: Highlighter.matches(in: s, targets: targets))
        let texts = spans.map(\.text)
        XCTAssertEqual(texts, ["High", "raises", "the", "WHO", "estimate", "of", "children", "as", "Pfizer", "long-term", "data", "show"])
        XCTAssertFalse(texts.contains("blood") || texts.contains("pressure") || texts.contains("risk"))
        XCTAssertEqual(spans.first?.isProperNounLike, false)       // cümle başı
        XCTAssertEqual(spans.first { $0.text == "WHO" }?.isProperNounLike, true)
        XCTAssertEqual(spans.first { $0.text == "Pfizer" }?.isProperNounLike, true)
        XCTAssertEqual(spans.first { $0.text == "estimate" }?.isProperNounLike, false)
        for span in spans { XCTAssertEqual(String(s[span.range]), span.text) }
    }
}


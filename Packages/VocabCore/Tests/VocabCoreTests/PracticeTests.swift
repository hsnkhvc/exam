import XCTest
@testable import VocabCore

final class PracticeTests: XCTestCase {
    private func library() throws -> ContentLibrary { try ContentLibrary.load(from: Fixtures.contentDirectory) }

    // FR-21
    func testConnectorHitsPreferLongerForms() {
        let hits = ConnectorCatalog.hits(in: "Even though prices rose, demand grew because of exports.")
        XCTAssertEqual(hits.map(\.entry.text), ["even though", "because of"])
    }

    func testConnectorExercises() throws {
        let lib = try library()
        for section in ExamSection.allCases {
            let sources = PracticeGenerator.sentences(paragraphs: lib.paragraphs(in: section), words: lib.words(in: section))
            let exercises = PracticeGenerator.connectors(from: sources, count: 30, seed: "t-\(section.rawValue)")
            XCTAssertGreaterThanOrEqual(exercises.count, 20, "\(section)")
            for ex in exercises {
                XCTAssertEqual(ex.options.count, 5)
                XCTAssertEqual(Set(ex.options.map { $0.lowercased() }).count, 5)
                XCTAssertTrue(ex.prompt.contains(PracticeGenerator.blank))
                let entries = ex.options.map { o in ConnectorCatalog.entries.first { $0.text == o.lowercased() }! }
                let correct = entries[ex.answerIndex]
                for (i, e) in entries.enumerated() where i != ex.answerIndex {
                    XCTAssertNotEqual(e.group, correct.group, ex.prompt)   // aynı anlam grubu çeldirici olmaz
                    XCTAssertEqual(e.slot, correct.slot)
                }
                // Cümle başındaysa şıklar büyük harfle başlar.
                if ex.prompt.hasPrefix(PracticeGenerator.blank) {
                    XCTAssertTrue(ex.options.allSatisfy { $0.first!.isUppercase }, ex.prompt)
                }
                XCTAssertNotNil(ex.explanation)
            }
        }
    }

    // FR-22
    func testPrepositionItemsExcludeAmbiguousAndInfinitives() throws {
        let verb = Word(id: "v1", section: .health, band: .basic, word: "allow", partOfSpeech: "verb", meanings: ["izin vermek"],
                        patterns: [Bilingual(en: "allow to evaporate", tr: "buharlaşmaya bırakmak")],
                        example: Bilingual(en: "x", tr: "y"), synonyms: [], rank: 1)
        let evaporate = Word(id: "v2", section: .health, band: .basic, word: "evaporate", partOfSpeech: "verb", meanings: ["buharlaşmak"],
                             patterns: [], example: Bilingual(en: "x", tr: "y"), synonyms: [], rank: 2)
        let compete = Word(id: "v3", section: .health, band: .basic, word: "compete", partOfSpeech: "verb", meanings: ["yarışmak"],
                           patterns: [Bilingual(en: "compete with rivals", tr: "rakiplerle yarışmak"),
                                      Bilingual(en: "compete for funds", tr: "fon için yarışmak")],
                           example: Bilingual(en: "x", tr: "y"), synonyms: [], rank: 3)
        let rely = Word(id: "v4", section: .health, band: .basic, word: "rely", partOfSpeech: "verb", meanings: ["güvenmek"],
                        patterns: [Bilingual(en: "heavily rely on", tr: "büyük ölçüde güvenmek")],
                        example: Bilingual(en: "x", tr: "y"), synonyms: [], rank: 4)
        let all = [verb, evaporate, compete, rely]
        let items = PracticeGenerator.prepositionItems(in: all, allWords: all)
        XCTAssertEqual(items.map(\.pattern.en), ["heavily rely on"])
    }

    func testPrepositionExercises() throws {
        let lib = try library()
        let all = ExamSection.allCases.flatMap { lib.words(in: $0) }
        for section in ExamSection.allCases {
            let exercises = PracticeGenerator.prepositionExercises(words: lib.words(in: section), allWords: all, count: 12, seed: "p")
            XCTAssertEqual(exercises.count, 12, "\(section)")
            XCTAssertLessThanOrEqual(exercises.filter { $0.options[$0.answerIndex] == "of" }.count, 4)
            for ex in exercises {
                XCTAssertEqual(Set(ex.options).count, 5)
                XCTAssertTrue(ex.options.allSatisfy(PracticeGenerator.prepositions.contains))
                XCTAssertEqual(ex.prompt.components(separatedBy: PracticeGenerator.blank).count, 2)
            }
        }
    }

    // FR-20
    func testTranslationsUseReadParagraphsAndSimilarLengths() throws {
        let lib = try library()
        let paragraphs = lib.paragraphs(in: .health)
        let read = Array(paragraphs.prefix(1))
        let pool = Array(paragraphs.prefix(5))
        let exercises = PracticeGenerator.translations(read: read, pool: pool, count: 10, seed: "c")
        XCTAssertFalse(exercises.isEmpty)
        var sawEnglishPrompt = false, sawTurkishPrompt = false
        for ex in exercises {
            XCTAssertEqual(ex.paragraphID, read[0].id)
            XCTAssertEqual(Set(ex.options).count, 5)
            let answer = ex.options[ex.answerIndex]
            for o in ex.options {
                XCTAssertLessThanOrEqual(abs(Double(o.count - answer.count)) / Double(answer.count), 0.30 + 1e-9)
            }
            let sentence = read[0].sentences.first { $0.en == ex.prompt || $0.tr == ex.prompt }
            XCTAssertNotNil(sentence)
            if sentence?.en == ex.prompt { sawEnglishPrompt = true; XCTAssertEqual(answer, sentence?.tr) }
            if sentence?.tr == ex.prompt { sawTurkishPrompt = true; XCTAssertEqual(answer, sentence?.en) }
            // Çeldiriciler yalnızca erişilebilir paragraflardan gelir.
            let poolTexts = Set(pool.flatMap { $0.sentences.flatMap { [$0.en, $0.tr] } })
            XCTAssertTrue(ex.options.allSatisfy(poolTexts.contains))
        }
        XCTAssertTrue(sawEnglishPrompt && sawTurkishPrompt)
    }

    func testNoTranslationsWithoutReadParagraphs() throws {
        let lib = try library()
        XCTAssertTrue(PracticeGenerator.translations(read: [], pool: lib.paragraphs(in: .health), count: 5, seed: "x").isEmpty)
    }
}

extension PracticeTests {
    func testSentenceInitialConnectorShowsPreviousSentence() {
        let p = Paragraph(id: "p1", section: .health, order: 1, title: "t",
                          sentences: [Bilingual(en: "Exercise helps the heart.", tr: "a"),
                                      Bilingual(en: "However, too much can be harmful.", tr: "b")],
                          targets: [], questionIDs: [], approved: false)
        let lone = Word(id: "w1", section: .health, band: .basic, word: "x", partOfSpeech: "noun", meanings: ["x"], patterns: [],
                        example: Bilingual(en: "However, nobody came.", tr: "c"), synonyms: [], rank: 1)
        let ex = PracticeGenerator.connectors(from: PracticeGenerator.sentences(paragraphs: [p], words: [lone]), count: 5, seed: "s")
        XCTAssertEqual(ex.count, 1)   // bağlamsız örnek cümle sorulmaz
        XCTAssertEqual(ex.first?.prompt, "Exercise helps the heart. _____, too much can be harmful.")
    }
}

import XCTest
@testable import VocabCore

final class ContentTests: XCTestCase {
    func testBundledContentIsValid() throws {
        let lib = try ContentLibrary.load(from: Fixtures.contentDirectory)
        let issues = ContentValidator.validate(lib)
        for issue in issues { print(issue) }
        XCTAssertEqual(ContentValidator.errors(issues), [], "İçerik hataları var")
    }

    func testContentSizeLimit() throws {
        let files = try FileManager.default.contentsOfDirectory(at: Fixtures.contentDirectory, includingPropertiesForKeys: [.fileSizeKey])
        let total = try files.reduce(0) { $0 + (try $1.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) }
        XCTAssertLessThan(total, ContentValidator.maxContentBytes)
    }

    func testLibraryLookups() throws {
        let lib = try ContentLibrary.load(from: Fixtures.contentDirectory)
        XCTAssertEqual(lib.word(matching: "Significant", preferring: .health)?.id, "sag-0008") // T-06
        XCTAssertNil(lib.word(matching: "zebra", preferring: nil))
        let p = lib.paragraphs(in: .health)[0]
        XCTAssertEqual(p.label, "HEALTH SCIENCES · READING 01")
        XCTAssertEqual(lib.questions(for: p).count, 3)
        XCTAssertFalse(lib.version.isEmpty)
    }

    func testCorrectAnswerIsNotUsuallyTheLongest() throws {
        let lib = try ContentLibrary.load(from: Fixtures.contentDirectory)
        for section in ExamSection.allCases {
            let items = lib.questions(in: section).map { (options: $0.options, answer: $0.answerIndex) }
            XCTAssertLessThan(AnswerLength.longestShare(items), 0.3, section.rawValue)
            // Türler ayrı ayrı da dengeli olmalı: toplam oran, tek bir türdeki ipucunu gizleyebilir.
            for kind in [QuestionKind.mainIdea, .inference, .context] {
                let ofKind = lib.questions(in: section).filter { $0.kind == kind }.map { (options: $0.options, answer: $0.answerIndex) }
                XCTAssertLessThan(AnswerLength.longestShare(ofKind), 0.3, "\(section.rawValue) \(kind.rawValue)")
            }
        }
        XCTAssertEqual(AnswerLength.longestShare([(options: ["a", "bbb"], answer: 1), (options: ["aa", "bb"], answer: 0)]), 0.5)
    }

    func testValidatorCatchesProblems() {
        let w = Word(id: "x-1", section: .health, band: .basic, word: "risk", partOfSpeech: "noun", meanings: ["risk"],
                     patterns: [], example: Bilingual(en: "No match here.", tr: "Yok."), rank: 1)
        let content = SectionContent(version: "t", section: .health, words: [w], paragraphs: [], questions: [])
        let issues = ContentValidator.errors(ContentValidator.validate(ContentLibrary(sections: [content])))
        XCTAssertTrue(issues.contains { $0.id == "x-1" && $0.message.contains("örnek cümlede") })
        XCTAssertTrue(issues.contains { $0.id == "x-1" && $0.message.contains("üç bağlam") })
        XCTAssertTrue(issues.contains { $0.id == "fen" }, "eksik bölüm dosyası")
    }
}

import XCTest
@testable import VocabCore

final class ExerciseTests: XCTestCase {
    func testOccurrence() {
        XCTAssertEqual(ExerciseGenerator.occurrence(of: "rely", in: "Modern farming relies on data.").map { String("Modern farming relies on data."[$0]) }, "relies")
        XCTAssertEqual(ExerciseGenerator.occurrence(of: "derive", in: "Many medicines are derived from plants.").map { String("Many medicines are derived from plants."[$0]) }, "derived")
        XCTAssertNil(ExerciseGenerator.occurrence(of: "sign", in: "A significant change."))
    }

    func testGeneratesFiveWithSamePosDistractors() throws { // FR-08
        let lib = try ContentLibrary.load(from: Fixtures.contentDirectory)
        let words = lib.words(in: .health)
        let ex = ExerciseGenerator.make(count: 5, focus: Array(words.prefix(5)), pool: words, seed: "2027-01-12")
        XCTAssertEqual(ex.count, 5)
        XCTAssertTrue(ex.contains { $0.kind == .fillBlank })
        XCTAssertTrue(ex.contains { $0.kind == .synonym })
        for e in ex {
            XCTAssertEqual(e.options.count, 5)
            XCTAssertEqual(Set(e.options).count, 5)
            let target = lib.wordsByID[e.wordID]!
            if e.kind == .fillBlank {
                XCTAssertTrue(e.prompt.contains(ExerciseGenerator.blank))
                for o in e.options {
                    XCTAssertEqual(words.first { $0.word == o }?.partOfSpeech, target.partOfSpeech, "çeldirici aynı türden olmalı")
                }
            } else {
                XCTAssertTrue(target.synonyms.contains(e.options[e.answerIndex]))
            }
        }
        // Aynı tohum aynı soruları üretir
        XCTAssertEqual(ex, ExerciseGenerator.make(count: 5, focus: Array(words.prefix(5)), pool: words, seed: "2027-01-12"))
    }

    func testSynonymsAreNeverDistractors() throws {
        let lib = try ContentLibrary.load(from: Fixtures.contentDirectory)
        for section in ExamSection.allCases {
            let words = lib.words(in: section)
            for (i, word) in words.enumerated() {
                let exercises = ExerciseGenerator.make(count: 2, focus: [word], pool: words, seed: "s\(i)")
                for e in exercises where e.wordID == word.id {
                    let distractors = e.options.enumerated().filter { $0.offset != e.answerIndex }.map(\.element)
                    for d in distractors {
                        guard let dw = words.first(where: { $0.word == d }) else { continue }
                        if e.kind == .fillBlank {
                            XCTAssertFalse(ExerciseGenerator.interchangeable(dw, word), "\(word.word): \(d) eş anlamlı çeldirici")
                        } else {
                            XCTAssertFalse(dw.synonyms.contains(e.options[e.answerIndex]), "\(word.word): \(d) da doğru olabilir")
                        }
                    }
                }
            }
        }
    }
}

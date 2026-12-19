import XCTest
@testable import VocabCore

final class LevelTestTests: XCTestCase {
    func makeQuestions() -> ([Question], [String: Word]) {
        var words: [String: Word] = [:]
        var qs: [Question] = []
        for (band, n) in [(Band.basic, 8), (.academic, 8), (.field, 8)] {
            for i in 0..<n {
                let id = "\(band.rawValue)-\(i)"
                words[id] = Fixtures.word(id, band, rank: words.count + 1)
                qs.append(Question(id: "q-\(id)", kind: .level, wordID: id, text: "?", options: ["a", "b", "c", "d", "e"],
                                   answerIndex: 0, explanation: ""))
            }
        }
        return (qs, words)
    }

    func testPicks7_7_6() {
        let (qs, words) = makeQuestions()
        let picked = LevelTest.pickQuestions(from: qs, wordsByID: words)
        XCTAssertEqual(picked.count, 20)
        XCTAssertEqual(picked.filter { words[$0.wordID!]!.band == .field }.count, 6)
    }

    func testBasicFullAcademicHalf() { // T-10
        let (qs, words) = makeQuestions()
        let picked = LevelTest.pickQuestions(from: qs, wordsByID: words)
        var answers: [String: Int] = [:]
        var academicCount = 0
        for q in picked {
            switch words[q.wordID!]!.band {
            case .basic: answers[q.id] = 0
            case .academic:
                answers[q.id] = academicCount < 4 ? 0 : 1 // 4/7 ≈ %57
                academicCount += 1
            case .field: answers[q.id] = 1
            }
        }
        let result = LevelTest.evaluate(questions: picked, answers: answers, wordsByID: words)
        XCTAssertEqual(result.familiarBands, [.basic])
        XCTAssertEqual(result.level, .intermediate)
    }

    func testThresholdSeventyPercent() {
        let (qs, words) = makeQuestions()
        let picked = LevelTest.pickQuestions(from: qs, wordsByID: words)
        let basic = picked.filter { words[$0.wordID!]!.band == .basic }
        // 5/7 ≈ %71 → geçer
        var answers = Dictionary(uniqueKeysWithValues: basic.prefix(5).map { ($0.id, 0) })
        XCTAssertTrue(LevelTest.evaluate(questions: picked, answers: answers, wordsByID: words).familiarBands.contains(.basic))
        // 4/7 ≈ %57 → geçmez
        answers = Dictionary(uniqueKeysWithValues: basic.prefix(4).map { ($0.id, 0) })
        XCTAssertFalse(LevelTest.evaluate(questions: picked, answers: answers, wordsByID: words).familiarBands.contains(.basic))
    }

    func testSkipped() { // T-09
        XCTAssertEqual(LevelTest.skipped.level, .beginner)
        XCTAssertTrue(LevelTest.skipped.familiarBands.isEmpty)
    }
}

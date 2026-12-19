import XCTest
@testable import VocabCore

final class SpacedRepetitionTests: XCTestCase {
    let today = Fixtures.day("2027-01-12")

    func testIntroduceSchedulesTomorrow() {
        let s = SpacedRepetition.introduce(.new, today: today)
        XCTAssertEqual(s.status, .learning)
        XCTAssertEqual(s.nextReview, today.adding(days: 1))
    }

    func testIntervalsOneThreeSevenFourteenThirty() {
        var s = SpacedRepetition.introduce(.new, today: today)
        var gaps: [Int] = [s.intervalDays]
        for _ in 0..<5 {
            s = SpacedRepetition.review(s, grade: .good, today: today).state
            gaps.append(s.intervalDays)
        }
        XCTAssertEqual(gaps, [1, 3, 7, 14, 30, 30])
        XCTAssertEqual(s.status, .learned)
    }

    func testHardKeepsInterval() {
        var s = SpacedRepetition.introduce(.new, today: today)
        s = SpacedRepetition.review(s, grade: .good, today: today).state // 3 gün
        let out = SpacedRepetition.review(s, grade: .hard, today: today)
        XCTAssertEqual(out.state.stage, 1)
        XCTAssertEqual(out.state.nextReview, today.adding(days: 3))
        XCTAssertFalse(out.repeatInSession)
    }

    func testAgainResetsAndRepeatsInSession() {
        var s = SpacedRepetition.introduce(.new, today: today)
        s = SpacedRepetition.review(s, grade: .good, today: today).state
        s = SpacedRepetition.review(s, grade: .good, today: today).state // 7 gün → öğrenildi
        XCTAssertEqual(s.status, .learned)
        let out = SpacedRepetition.review(s, grade: .again, today: today)
        XCTAssertEqual(out.state.stage, 0)
        XCTAssertTrue(out.repeatInSession)
        XCTAssertEqual(out.state.status, .learning)
        // Aynı oturumda yeniden: Biliyorum yarına bırakır.
        let again = SpacedRepetition.review(out.state, grade: .good, today: today, relearning: true)
        XCTAssertEqual(again.state.nextReview, today.adding(days: 1))
    }

    func testTwoAgainsMakeHard() { // FR-09
        var s = SpacedRepetition.introduce(.new, today: today)
        let first = SpacedRepetition.review(s, grade: .again, today: today)
        XCTAssertFalse(first.becameHard)
        s = first.state
        let second = SpacedRepetition.review(s, grade: .again, today: today)
        XCTAssertTrue(second.becameHard)
        XCTAssertTrue(second.state.isHard)
    }

    func testFamiliarEntersWithLongInterval() {
        let s = SpacedRepetition.markFamiliar(.new, today: today)
        XCTAssertEqual(s.status, .familiar)
        XCTAssertEqual(s.nextReview, today.adding(days: 14))
    }
}

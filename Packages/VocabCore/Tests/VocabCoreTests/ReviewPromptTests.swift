import XCTest
@testable import VocabCore

final class ReviewPromptTests: XCTestCase {
    let today = Day(year: 2027, month: 3, day: 1)

    func testNeedsStreak() {
        XCTAssertFalse(ReviewPromptPolicy.shouldAsk(streak: 2, today: today, lastAsked: nil, lastAskedVersion: nil, currentVersion: "1.0"))
        XCTAssertTrue(ReviewPromptPolicy.shouldAsk(streak: 3, today: today, lastAsked: nil, lastAskedVersion: nil, currentVersion: "1.0"))
    }

    func testOncePerVersionAndGap() {
        let recent = today.adding(days: -30)
        let old = today.adding(days: -150)
        XCTAssertFalse(ReviewPromptPolicy.shouldAsk(streak: 10, today: today, lastAsked: old, lastAskedVersion: "1.0", currentVersion: "1.0"))
        XCTAssertFalse(ReviewPromptPolicy.shouldAsk(streak: 10, today: today, lastAsked: recent, lastAskedVersion: "1.0", currentVersion: "1.1"))
        XCTAssertTrue(ReviewPromptPolicy.shouldAsk(streak: 10, today: today, lastAsked: old, lastAskedVersion: "1.0", currentVersion: "1.1"))
    }
}

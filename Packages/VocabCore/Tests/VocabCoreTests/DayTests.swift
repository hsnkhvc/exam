import XCTest
@testable import VocabCore

final class DayTests: XCTestCase {
    func testArithmetic() {
        let d = Fixtures.day("2026-12-30")
        XCTAssertEqual(d.adding(days: 3).iso, "2027-01-02")
        XCTAssertEqual(d.days(until: Fixtures.day("2027-02-28")), 60)
        XCTAssertEqual(Fixtures.day("2027-02-28").days(until: d), -60)
        XCTAssertTrue(d < d.adding(days: 1))
    }

    func testCodable() throws {
        let data = try JSONEncoder().encode([Fixtures.day("2027-03-28")])
        XCTAssertEqual(String(data: data, encoding: .utf8), "[\"2027-03-28\"]")
        XCTAssertEqual(try JSONDecoder().decode([Day].self, from: data).first?.iso, "2027-03-28")
    }

    func testCountdown() {
        XCTAssertEqual(Countdown(today: Fixtures.day("2027-02-27"), exam: Fixtures.day("2027-02-28")).text, "Sınava 1 gün")
        XCTAssertTrue(Countdown(today: Fixtures.day("2027-03-01"), exam: Fixtures.day("2027-02-28")).isPast) // T-14
    }
}

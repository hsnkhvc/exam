import XCTest
@testable import VocabCore

final class MockExamTests: XCTestCase {
    func testDistributionsHaveEightyQuestions() {
        for section in ExamSection.allCases {
            XCTAssertEqual(MockExamFormat.distribution(for: section).map(\.1).reduce(0, +), 80, section.rawValue)
        }
        XCTAssertFalse(MockExamFormat.distribution(for: .health).contains { $0.0 == .dialogue })
        XCTAssertTrue(MockExamFormat.distribution(for: .yds).contains { $0.0 == .restatement })
    }

    func testBundledMockExamsAreValid() throws {
        let exams = try MockExamLoader.load(from: Fixtures.contentDirectory)
        for section in ExamSection.allCases {
            XCTAssertFalse(exams.filter { $0.section == section }.isEmpty, "\(section.rawValue) için deneme yok")
        }
        for exam in exams {
            XCTAssertEqual(MockExamValidator.problems(in: exam), [], exam.id)
        }
        XCTAssertEqual(Set(exams.map(\.id)).count, exams.count)
    }

    func testScoring() throws {
        let exam = try XCTUnwrap(MockExamLoader.load(from: Fixtures.contentDirectory).first)
        let qs = exam.questions
        var answers: [String: Int] = [:]
        for q in qs.prefix(40) { answers[q.id] = q.answer }
        for q in qs.dropFirst(40).prefix(10) { answers[q.id] = (q.answer + 1) % 5 }
        let result = MockExamResult(exam: exam, answers: answers)
        XCTAssertEqual(result.correct, 40)
        XCTAssertEqual(result.wrong, 10)
        XCTAssertEqual(result.empty, 30)
        XCTAssertEqual(result.points, 50, accuracy: 0.001)
        XCTAssertEqual(result.byKind.map(\.total).reduce(0, +), 80)
        XCTAssertEqual(result.byKind.map(\.correct).reduce(0, +), 40)
    }

    func testValidatorCatchesBrokenExam() throws {
        var exam = try XCTUnwrap(MockExamLoader.load(from: Fixtures.contentDirectory).first)
        exam.groups[0].questions[0].options.removeLast()
        exam.groups[0].questions[1].number = 99
        let problems = MockExamValidator.problems(in: exam)
        XCTAssertTrue(problems.contains { $0.contains("4 şık") })
        XCTAssertTrue(problems.contains { $0.contains("numarası 99") })
    }
}

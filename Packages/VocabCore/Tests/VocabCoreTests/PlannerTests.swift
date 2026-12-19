import XCTest
@testable import VocabCore

final class PlannerTests: XCTestCase {
    func input(today: String, exam: String, words: [Word], progress: [String: SRSState] = [:]) -> PlannerInput {
        PlannerInput(today: Fixtures.day(today), examDate: Fixtures.day(exam), section: .health, words: words,
                     paragraphs: [], progress: progress, paragraphReadDays: [:])
    }

    func testQuotaFormula() { // T-11
        XCTAssertEqual(DailyPlanner.newWordQuota(remainingNew: 600, daysUntilExam: 60), 12)
        XCTAssertEqual(DailyPlanner.newWordQuota(remainingNew: 10, daysUntilExam: 100), 5)   // en az 5
        XCTAssertEqual(DailyPlanner.newWordQuota(remainingNew: 1000, daysUntilExam: 20), 30) // en çok 30
        XCTAssertEqual(DailyPlanner.newWordQuota(remainingNew: 3, daysUntilExam: 100), 3)    // kalandan fazla değil
    }

    func testSixtyDaysSixHundredWords() { // T-11
        let plan = DailyPlanner.makePlan(input(today: "2026-12-30", exam: "2027-02-28", words: Fixtures.section()))
        XCTAssertEqual(plan.daysUntilExam, 60)
        XCTAssertEqual(plan.newWordIDs.count, 12)
        XCTAssertEqual(plan.exerciseTarget, 5)
    }

    func testFinalWeekNoNewWords() { // T-12
        let plan = DailyPlanner.makePlan(input(today: "2027-02-23", exam: "2027-02-28", words: Fixtures.section()))
        XCTAssertTrue(plan.newWordIDs.isEmpty)
        XCTAssertTrue(plan.isFinalWeek)
    }

    func testSkippedTestStartsWithBasicBand() { // T-09
        let words = Fixtures.section()
        let plan = DailyPlanner.makePlan(input(today: "2026-12-30", exam: "2027-02-28", words: words))
        XCTAssertEqual(plan.newWordIDs.first, "w0000")
        XCTAssertTrue(plan.newWordIDs.allSatisfy { id in words.first { $0.id == id }?.band == .basic })
    }

    func testFamiliarBasicStartsAcademic() { // T-10
        let words = Fixtures.section()
        let today = Fixtures.day("2026-12-30")
        var progress: [String: SRSState] = [:]
        for w in words where w.band == .basic { progress[w.id] = SpacedRepetition.markFamiliar(.new, today: today) }
        let plan = DailyPlanner.makePlan(input(today: today.iso, exam: "2027-02-28", words: words, progress: progress))
        XCTAssertTrue(plan.newWordIDs.allSatisfy { id in words.first { $0.id == id }?.band == .academic })
        // 400 kalan ÷ 53 = 7,5 → 8
        XCTAssertEqual(plan.newWordIDs.count, 8)
    }

    func testMissedDaysRedistributeAndCapReviews() { // T-13
        let words = Fixtures.section()
        let day1 = Fixtures.day("2026-12-30")
        var progress: [String: SRSState] = [:]
        // 80 kelime 31 Aralık'ta vadeli.
        for w in words.prefix(80) {
            var s = SpacedRepetition.introduce(.new, today: day1)
            s.nextReview = day1.adding(days: 1)
            progress[w.id] = s
        }
        // İki gün açılmadı: 2 Ocak.
        let plan = DailyPlanner.makePlan(input(today: "2027-01-02", exam: "2027-02-28", words: words, progress: progress))
        XCTAssertEqual(plan.reviewTarget, 50)
        // 520 kalan ÷ (57 − 7) = 10,4 → 11; kaçırılan kelimeler kalan günlere dağıldı.
        XCTAssertEqual(plan.newWordIDs.count, 11)
        let due = DailyPlanner.dueReviewIDs(progress: progress, today: Fixtures.day("2027-01-02"))
        XCTAssertEqual(due.count, 50)
    }

    func testStreak() { // FR-03, T-13
        let d = Fixtures.day("2027-01-10")
        var s = StreakState().completing(today: d)
        XCTAssertEqual(s.count, 1)
        s = s.completing(today: d)
        XCTAssertEqual(s.count, 1, "aynı gün ikinci kez artmaz")
        s = s.completing(today: d.adding(days: 1))
        XCTAssertEqual(s.count, 2)
        XCTAssertEqual(s.refreshed(today: d.adding(days: 2)).count, 2)
        XCTAssertEqual(s.refreshed(today: d.adding(days: 3)).count, 0, "iki gün açılmazsa seri sıfırlanır")
    }

    func testPlanCompletion() {
        let plan = DailyPlan(date: Fixtures.day("2027-01-10"), section: .health, newWordIDs: ["a", "b"], reviewTarget: 2,
                             paragraphID: "p", exerciseTarget: 5, isFinalWeek: false, daysUntilExam: 40)
        var record = DailyPlanRecord(plan: plan)
        XCTAssertFalse(record.isComplete)
        record.progress.learnedNewWordIDs = ["a", "b"]
        record.progress.reviewsDone = 2
        record.progress.paragraphDone = true
        XCTAssertEqual(record.completion, 0.75, accuracy: 0.001)
        record.progress.exercisesDone = 5
        XCTAssertTrue(record.isComplete)
    }

    func testParagraphChoice() {
        let paras = (1...3).map { Paragraph(id: "p\($0)", section: .health, order: $0, title: "", sentences: [], targets: [], questionIDs: []) }
        var inp = input(today: "2027-01-10", exam: "2027-02-28", words: [])
        inp.paragraphs = paras
        inp.paragraphReadDays = ["p1": Fixtures.day("2027-01-08")]
        XCTAssertEqual(DailyPlanner.chooseParagraph(inp)?.id, "p2")
        inp.paragraphReadDays = ["p1": Fixtures.day("2027-01-08"), "p2": Fixtures.day("2027-01-05"), "p3": Fixtures.day("2027-01-09")]
        XCTAssertEqual(DailyPlanner.chooseParagraph(inp)?.id, "p2")
    }
}

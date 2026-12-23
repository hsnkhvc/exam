import Foundation
import SwiftData
import VocabCore

/// Mağaza ekran görüntüleri için örnek durum: yalnızca UI testinde `-storeDemo` ile kurulur.
/// Sağlık bölümü seçili, 12 günlük seri, 90 kelime tekrarda, 8 paragraf okunmuş, bir deneme bitmiş.
extension AppModel {
    static let isStoreDemo = ProcessInfo.processInfo.arguments.contains("-storeDemo")

    func seedStoreDemo() {
        guard Self.isUITesting else { return }
        let section = ExamSection.health
        let exam = ExamCalendar.suggested(for: section)
        let s = SectionSettings(section: section.rawValue)
        s.examID = exam.id
        s.examName = exam.name
        s.examDate = exam.date.iso
        s.level = Level.intermediate.rawValue
        s.levelTestDone = true
        context.insert(s)

        updateSettings {
            $0.activeSection = section.rawValue
            $0.onboardingDone = true
            $0.streak = StreakState(count: 12, lastCompletedDay: today.adding(days: -1))
        }

        for (i, word) in content.words(in: section).prefix(90).enumerated() {
            let p = WordProgress(wordID: word.id, section: section.rawValue)
            let due = i % 6 == 0
            p.srs = SRSState(status: i < 45 ? .learned : .learning, stage: i % 5,
                             nextReview: due ? today : today.adding(days: 1 + i % 13))
            p.isFavorite = i % 11 == 3
            context.insert(p)
        }

        for (i, paragraph) in content.paragraphs(in: section).prefix(8).enumerated() {
            let r = ParagraphProgress(paragraphID: paragraph.id, section: section.rawValue)
            r.readOn = today.adding(days: i - 9).iso
            r.answeredCount = 3
            r.correctCount = i % 3 == 0 ? 2 : 3
            context.insert(r)
        }

        if let mock = mockExams(section).first {
            let attempt = MockAttempt(examID: mock.id, section: section.rawValue)
            var answers: [String: Int] = [:]
            for (i, q) in mock.questions.enumerated() {
                switch i % 9 {
                case 4: answers[q.id] = (q.answer + 2) % q.options.count
                case 7 where i > 60: continue
                default: answers[q.id] = q.answer
                }
            }
            attempt.answers = answers
            attempt.elapsedSeconds = 2 * 3600 + 31 * 60 + 8
            attempt.startedAt = Date().addingTimeInterval(-86_400)
            attempt.finishedAt = Date().addingTimeInterval(-86_400 + 9068)
            attempt.correctCount = MockExamResult(exam: mock, answers: answers).correct
            context.insert(attempt)
        }
        save()
        rebuildPlan()
    }
}

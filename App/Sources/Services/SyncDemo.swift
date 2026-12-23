import Foundation
import SwiftData
import VocabCore

/// UI testi için iCloud'dan gelmiş gibi duran kayıtlar (`-syncDemo`): eski cihazın gerçek ayarları ve yeni
/// kurulumun daha yeni tarihli boş ayar kaydı. Ücretsiz 100 kelimenin hepsi eski cihazda
/// öğrenilmiş, yeni cihazda ise seviye testiyle "tanıdık" işaretlenmiştir.
enum SyncDemo {
    static let isActive = ProcessInfo.processInfo.arguments.contains("-syncDemo")

    @MainActor
    static func seed(_ context: ModelContext, content: ContentLibrary) {
        let section = ExamSection.health
        let today = Day.today()
        let monthAgo = Date().addingTimeInterval(-30 * 86_400)

        let real = UserSettings()
        var snapshot = SettingsSnapshot(updatedAt: monthAgo)
        snapshot.activeSection = section.rawValue
        snapshot.onboardingDone = true
        snapshot.streak = StreakState(count: 12, lastCompletedDay: today.adding(days: -1))
        real.snapshot = snapshot
        context.insert(real)
        context.insert(UserSettings())  // yeni cihazın boş kaydı

        let exam = ExamCalendar.suggested(for: section)
        let tested = SectionSettings(section: section.rawValue)
        tested.level = Level.intermediate.rawValue
        tested.levelTestDone = true
        tested.updatedAt = monthAgo
        let chosen = SectionSettings(section: section.rawValue)
        for s in [tested, chosen] {
            s.examID = exam.id
            s.examName = exam.name
            s.examDate = exam.date.iso
            context.insert(s)
        }

        let words = content.words(in: section)
        let free = AccessPolicy.freeWordIDs(in: words)
        for word in words where free.contains(word.id) {
            let p = WordProgress(wordID: word.id, section: section.rawValue)
            p.srs = SRSState(status: .learned, stage: 3, nextReview: today.adding(days: 9))
            p.updatedAt = monthAgo
            context.insert(p)
            let familiar = WordProgress(wordID: word.id, section: section.rawValue)
            familiar.srs = SpacedRepetition.markFamiliar(.new, today: today)
            context.insert(familiar)
        }
        try? context.save()
    }
}

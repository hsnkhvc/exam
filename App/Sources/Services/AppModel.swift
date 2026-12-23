import CoreData
import Foundation
import Observation
import SwiftData
import UIKit
import VocabCore

/// Tekrar kartında gösterilecek öğe: içerik kelimesi ya da kişisel kelime.
struct ReviewItem: Identifiable, Hashable {
    var id: String            // WordProgress.wordID
    var front: String
    var pattern: String?
    var meaning: String
    var patternTranslation: String?
    var example: Bilingual?
    var wordID: String?       // içerik kelimesiyse
}

enum MainTab: Hashable {
    case today, words, stats, settings
}

@MainActor
@Observable
final class AppModel {
    let container: ModelContainer
    let content: ContentLibrary
    let contentError: String?
    let mockExams: [MockExam]
    let purchases: PurchaseManager
    let cloudEnabled: Bool

    var today: Day = .today()
    /// Ayarların bellekteki değeri. Yalnızca `updateSettings` ile değişir; kayda oradan yazılır.
    private(set) var settings: SettingsSnapshot
    var planRecord: DailyPlanRecord?
    /// Arayüzün SwiftData değişikliklerini yeniden okuması için sayaç.
    var revision = 0

    // Gezinme
    var selectedTab: MainTab = .today
    var linkedWord: Word?
    var showLinkedReview = false
    var showICloudNotice = false

    @ObservationIgnored private var remoteChangeObserver: NSObjectProtocol?
    @ObservationIgnored private var dedupeTask: Task<Void, Never>?
    /// Son planın hesaplandığı sınav günü; eşitlemeyle değişirse plan yenilenir.
    @ObservationIgnored private var plannedExamDay: Day?

    var context: ModelContext { container.mainContext }

    /// UI testlerinde sistem izin pencereleri açılmaz.
    static let isUITesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")

    init(container: ModelContainer, cloudEnabled: Bool, content: ContentLibrary, contentError: String?,
         mockExams: [MockExam] = []) {
        self.container = container
        self.cloudEnabled = cloudEnabled
        self.content = content
        self.contentError = contentError
        self.mockExams = mockExams
        self.purchases = PurchaseManager()
        let ctx = container.mainContext
        Persistence.deduplicate(ctx)
        // Kayıt yoksa ilk kurulum bitene kadar oluşturulmaz: yeni cihazın boş kaydı iCloud'a çıkmasın.
        settings = Persistence.mergeSettings(ctx) ?? SettingsSnapshot()
        // iCloud kapalıysa bir kez bilgi verilir (FR-17).
        let noticeKey = "iCloudNoticeShown"
        if !cloudEnabled && !UserDefaults.standard.bool(forKey: noticeKey) {
            showICloudNotice = true
            UserDefaults.standard.set(true, forKey: noticeKey)
        }
        remoteChangeObserver = NotificationCenter.default.addObserver(
            forName: .NSPersistentStoreRemoteChange, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.scheduleRemoteMerge() }
        }
        refreshDay()
        Task { await purchases.load(); afterPurchasesChanged() }
    }

    // MARK: - Bölüm ve ayarlar

    var activeSection: ExamSection {
        get { ExamSection(rawValue: settings.activeSection) ?? .health }
        set {
            updateSettings {
                $0.activeSection = newValue.rawValue
                $0.updatedAt = Date()
            }
            rebuildPlan()
        }
    }

    /// Ayarı değiştirir ve kayda yazar. Önce kayıtlar birleştirilir ki başka cihazdan gelen değer ezilmesin.
    func updateSettings(_ change: (inout SettingsSnapshot) -> Void) {
        if let stored = Persistence.mergeSettings(context) { settings = stored }
        change(&settings)
        if let record = (try? context.fetch(FetchDescriptor<UserSettings>()))?.first {
            record.snapshot = settings
        } else if settings.onboardingDone {
            let created = UserSettings()
            created.snapshot = settings
            context.insert(created)
        }
        save()
    }

    func sectionSettings(_ section: ExamSection) -> SectionSettings? {
        let raw = section.rawValue
        return try? context.fetch(FetchDescriptor<SectionSettings>(predicate: #Predicate { $0.section == raw })).first
    }

    var activeSectionSettings: SectionSettings? { sectionSettings(activeSection) }

    func isSectionSetUp(_ section: ExamSection) -> Bool { sectionSettings(section)?.examDay != nil }

    func setExam(for section: ExamSection, id: String, name: String, date: Day) {
        let s = sectionSettings(section) ?? {
            let created = SectionSettings(section: section.rawValue)
            context.insert(created)
            return created
        }()
        s.examID = id
        s.examName = name
        s.examDate = date.iso
        s.updatedAt = Date()
        save()
        if section == activeSection { rebuildPlan() }
    }

    var examDay: Day { activeSectionSettings?.examDay ?? ExamCalendar.suggested(for: activeSection).date }
    var examName: String { activeSectionSettings?.examName ?? ExamCalendar.suggested(for: activeSection).name }
    var countdown: Countdown { Countdown(today: today, exam: examDay) }

    func completeOnboarding(section: ExamSection) {
        updateSettings {
            $0.activeSection = section.rawValue
            $0.onboardingDone = true
            $0.updatedAt = Date()
        }
        rebuildPlan()
        Task {
            if settings.reminderEnabled && !Self.isUITesting { _ = await ReminderScheduler.requestAuthorization() }
            await rescheduleReminders()
        }
    }

    // MARK: - Erişim (FR-18)

    var hasPremium: Bool { purchases.hasPremium }

    func accessibleWordIDs(_ section: ExamSection) -> Set<String> {
        let words = content.words(in: section)
        return hasPremium ? Set(words.map(\.id)) : AccessPolicy.freeWordIDs(in: words)
    }

    func accessibleParagraphIDs(_ section: ExamSection) -> Set<String> {
        let paragraphs = content.paragraphs(in: section)
        return hasPremium ? Set(paragraphs.map(\.id)) : AccessPolicy.freeParagraphIDs(in: paragraphs)
    }

    /// FR-34: "Bu bölümde 600 kelime ve 50 paragraf var, 100 kelime ve 5 paragrafı açık."
    func contentSummary(_ section: ExamSection) -> String {
        let words = content.words(in: section).count
        let paragraphs = content.paragraphs(in: section).count
        if hasPremium { return "Bu bölümde \(words) kelime ve \(paragraphs) paragraf var; hepsi açık." }
        let openWords = min(words, AccessPolicy.freeWordsPerSection)
        let openParagraphs = min(paragraphs, AccessPolicy.freeParagraphsPerSection)
        return "Bu bölümde \(words) kelime ve \(paragraphs) paragraf var, \(openWords) kelime ve \(openParagraphs) paragrafı açık."
    }

    /// Bölümde paket olmadan açılmayan kelime var mı.
    func hasLockedWords(_ section: ExamSection) -> Bool {
        accessibleWordIDs(section).count < content.words(in: section).count
    }

    func isLocked(_ word: Word) -> Bool { !accessibleWordIDs(word.section).contains(word.id) }
    func isLocked(_ paragraph: Paragraph) -> Bool { !accessibleParagraphIDs(paragraph.section).contains(paragraph.id) }

    func afterPurchasesChanged() {
        rebuildPlan(keepProgress: true)
    }

    // MARK: - Kelime ilerlemesi

    func allProgress() -> [WordProgress] {
        (try? context.fetch(FetchDescriptor<WordProgress>())) ?? []
    }

    func progressRecord(_ wordID: String, create: Bool) -> WordProgress? {
        let id = wordID
        if let found = try? context.fetch(FetchDescriptor<WordProgress>(predicate: #Predicate { $0.wordID == id })).first {
            return found
        }
        guard create else { return nil }
        let section = content.wordsByID[wordID]?.section.rawValue ?? ""
        let record = WordProgress(wordID: wordID, section: section)
        context.insert(record)
        return record
    }

    func state(_ wordID: String) -> SRSState {
        _ = revision
        return progressRecord(wordID, create: false)?.srs ?? .new
    }

    /// Plan için ilerleme haritası: bölümün kelimeleri + kişisel kelimeler.
    func progressMap(_ section: ExamSection) -> [String: SRSState] {
        var map: [String: SRSState] = [:]
        for p in allProgress() where p.section == section.rawValue || p.isPersonal {
            map[p.wordID] = p.srs
        }
        return map
    }

    func isFavorite(_ wordID: String) -> Bool {
        _ = revision
        return progressRecord(wordID, create: false)?.isFavorite ?? false
    }

    func toggleFavorite(_ wordID: String) {
        guard let p = progressRecord(wordID, create: true) else { return }
        p.isFavorite.toggle()
        p.updatedAt = Date()
        save()
    }

    func markHard(_ wordID: String) {
        guard let p = progressRecord(wordID, create: true) else { return }
        p.isHard = true
        p.updatedAt = Date()
        save()
    }

    /// Yeni kelime öğrenildi: tekrara girer (FR-07) ve plan ilerler.
    func learnNewWord(_ word: Word) {
        guard let p = progressRecord(word.id, create: true) else { return }
        if p.srs.status == .new { p.srs = SpacedRepetition.introduce(p.srs, today: today) }
        save()
        updatePlanProgress { $0.learnedNewWordIDs.insert(word.id) }
    }

    @discardableResult
    func grade(_ item: ReviewItem, grade: ReviewGrade, relearning: Bool, countsTowardPlan: Bool) -> ReviewOutcome {
        let p = progressRecord(item.id, create: true)!
        let outcome = SpacedRepetition.review(p.srs, grade: grade, today: today, relearning: relearning)
        p.srs = outcome.state
        save()
        if countsTowardPlan { updatePlanProgress { $0.reviewsDone += 1 } }
        return outcome
    }

    func reviewItem(for progressID: String) -> ReviewItem? {
        if let word = content.wordsByID[progressID] {
            let pattern = word.patterns.first
            return ReviewItem(id: word.id, front: word.word, pattern: pattern?.en, meaning: word.meanings.joined(separator: ", "),
                              patternTranslation: pattern?.tr, example: word.example, wordID: word.id)
        }
        if progressID.hasPrefix("p-") {
            let uid = String(progressID.dropFirst(2))
            if let pw = try? context.fetch(FetchDescriptor<PersonalWord>(predicate: #Predicate { $0.uid == uid })).first {
                return ReviewItem(id: progressID, front: pw.lemma, pattern: nil,
                                  meaning: pw.meaning.isEmpty ? "(anlam girilmedi)" : pw.meaning,
                                  patternTranslation: nil,
                                  example: pw.context.isEmpty ? nil : Bilingual(en: pw.context, tr: pw.contextTranslation),
                                  wordID: nil)
            }
        }
        return nil
    }

    /// Bugün vadesi gelen tekrarlar (en çok 50).
    func dueReviewItems(limit: Int = DailyPlanner.maxReviews) -> [ReviewItem] {
        DailyPlanner.dueReviewIDs(progress: progressMap(activeSection), today: today, limit: limit)
            .compactMap(reviewItem(for:))
    }

    var pendingReviewCount: Int {
        _ = revision
        return DailyPlanner.dueReviewIDs(progress: progressMap(activeSection), today: today).count
    }

    // MARK: - Listeler (FR-09)

    func favoriteWordIDs() -> [String] {
        _ = revision
        return allProgress().filter(\.isFavorite).map(\.wordID)
    }

    func hardWordIDs() -> [String] {
        _ = revision
        return allProgress().filter(\.isHard).map(\.wordID)
    }

    func personalWords() -> [PersonalWord] {
        _ = revision
        return (try? context.fetch(FetchDescriptor<PersonalWord>(sortBy: [SortDescriptor(\.addedAt, order: .reverse)]))) ?? []
    }

    /// Kişisel listede bu kökte bir kelime var mı (aynı kelime iki kez eklenmesin).
    func personalWord(lemma: String) -> PersonalWord? {
        let key = lemma.lowercased().trimmingCharacters(in: .whitespaces)
        guard !key.isEmpty else { return nil }
        return personalWords().first { $0.lemma.lowercased() == key }
    }

    /// Kişisel listedeki kelimelerin metindeki biçimleri ve kökleri (paragrafta işaretlemek için).
    func personalWordForms() -> Set<String> {
        var forms = Set<String>()
        for pw in personalWords() {
            forms.insert(pw.lemma.lowercased())
            forms.insert(pw.text.lowercased())
        }
        return forms
    }

    /// Fotoğraftan ya da paragraftan eklenen kelime kişisel listeye ve tekrara girer (FR-11).
    func addPersonalWord(text: String, lemma: String, meaning: String,
                         source: String = "fotograf", sentence: Bilingual? = nil) {
        let pw = PersonalWord(text: text, lemma: lemma, meaning: meaning, section: activeSection.rawValue)
        pw.source = source
        if let sentence {
            pw.context = sentence.en
            pw.contextTranslation = sentence.tr
        }
        context.insert(pw)
        let progress = WordProgress(wordID: pw.progressID, section: "")
        progress.srs = SpacedRepetition.introduce(.new, today: today)
        context.insert(progress)
        save()
    }

    func delete(_ personal: PersonalWord) {
        if let p = progressRecord(personal.progressID, create: false) { context.delete(p) }
        context.delete(personal)
        save()
    }

    // MARK: - Paragraflar (FR-04, FR-05)

    func paragraphProgress(_ id: String) -> ParagraphProgress? {
        _ = revision
        let pid = id
        return try? context.fetch(FetchDescriptor<ParagraphProgress>(predicate: #Predicate { $0.paragraphID == pid })).first
    }

    func completeParagraph(_ paragraph: Paragraph, answers: [String: Int]) {
        let record = paragraphProgress(paragraph.id) ?? {
            let created = ParagraphProgress(paragraphID: paragraph.id, section: paragraph.section.rawValue)
            context.insert(created)
            return created
        }()
        let questions = content.questions(for: paragraph)
        record.readOn = today.iso
        record.answers = answers
        record.answeredCount = questions.filter { answers[$0.id] != nil }.count
        record.correctCount = questions.filter { answers[$0.id] == $0.answerIndex }.count
        record.updatedAt = Date()
        save()
        if planRecord?.plan.paragraphID == paragraph.id {
            updatePlanProgress { $0.paragraphDone = true }
        }
    }

    // MARK: - Alıştırma (FR-08)

    /// Günün 5 sorusu: 1 çeviri (okunmuş paragraf varsa), 1 bağlaç ya da edat (günlere göre sırayla),
    /// kalanı kelime soruları. Çeviri en çok 2 olabilir (FR-20); burada 1 tutulur.
    func todayExercises() -> [Exercise] {
        guard let plan = planRecord?.plan, plan.exerciseTarget > 0 else { return [] }
        let words = content.words(in: plan.section)
        let accessible = accessibleWordIDs(plan.section)
        let progress = progressMap(plan.section)
        let newWords = plan.newWordIDs.compactMap { content.wordsByID[$0] }
        let learning = words.filter { accessible.contains($0.id) && progress[$0.id]?.status == .learning }
        let pool = words.filter { accessible.contains($0.id) }
        let seed = "\(plan.date.iso)-\(plan.section.rawValue)"
        var extra: [Exercise] = []
        if plan.exerciseTarget >= 4 {
            // Yalnızca dünden önce okunan paragraflar: gün içinde paragraf okununca sorular kaymasın.
            extra += practiceExercises(.translation, count: 1, seed: seed, section: plan.section, readBefore: plan.date)
            let grammar: ExerciseKind = Self.stableParity(plan.date.iso) ? .connector : .preposition
            extra += practiceExercises(grammar, count: 1, seed: seed, section: plan.section)
        }
        let vocabulary = ExerciseGenerator.make(count: plan.exerciseTarget - extra.count, focus: newWords + learning,
                                                pool: pool, seed: seed)
        // Kelime soruları önce; çeviri ve dil bilgisi sonda.
        return vocabulary + extra
    }

    /// Süreçten sürece değişmeyen çift/tek seçimi (String.hashValue her açılışta değişir).
    static func stableParity(_ text: String) -> Bool {
        text.utf8.reduce(0) { ($0 &+ Int($1)) }.isMultiple(of: 2)
    }

    /// Okunmuş (3 sorusu yanıtlanmış) paragraflar; `before` verilirse o günden önce okunanlar.
    func readParagraphs(_ section: ExamSection, before: Day? = nil) -> [Paragraph] {
        let records = (try? context.fetch(FetchDescriptor<ParagraphProgress>())) ?? []
        let read = Set(records.filter { r in
            guard let iso = r.readOn else { return false }
            guard let before else { return true }
            return iso < before.iso
        }.map(\.paragraphID))
        return content.paragraphs(in: section).filter { read.contains($0.id) }
    }

    /// Ek alıştırmalar (FR-20, FR-21, FR-22). Yalnızca erişilebilir içerikten üretilir.
    func practiceExercises(_ kind: ExerciseKind, count: Int, seed: String? = nil,
                           section: ExamSection? = nil, readBefore: Day? = nil) -> [Exercise] {
        let section = section ?? activeSection
        let seed = seed ?? UUID().uuidString
        let accessibleWords = accessibleWordIDs(section)
        let accessibleParagraphs = accessibleParagraphIDs(section)
        let words = content.words(in: section).filter { accessibleWords.contains($0.id) }
        let paragraphs = content.paragraphs(in: section).filter { accessibleParagraphs.contains($0.id) }
        switch kind {
        case .translation:
            let read = readParagraphs(section, before: readBefore).filter { accessibleParagraphs.contains($0.id) }
            return PracticeGenerator.translations(read: read, pool: paragraphs, count: count, seed: seed,
                                                  startWithEnglish: Self.stableParity(seed))
        case .connector:
            return PracticeGenerator.connectors(from: PracticeGenerator.sentences(paragraphs: paragraphs, words: words),
                                                count: count, seed: seed)
        case .preposition:
            let all = ExamSection.allCases.flatMap { content.words(in: $0) }
            return PracticeGenerator.prepositionExercises(words: words, allWords: all, count: count, seed: seed,
                                                          showHint: UserDefaults.standard.object(forKey: Self.prepositionHintKey) as? Bool ?? true)
        default:
            return []
        }
    }

    static let prepositionHintKey = "prepositionHint"

    // MARK: - Yanlışlarım (FR-24)

    /// Her yanıt buraya bildirilir: yanlışsa listeye girer, listedeki soru üst üste iki kez doğru
    /// yanıtlanınca çıkar.
    func recordAnswer(questionID: String, correct: Bool, kind: ExerciseKind, exercise: Exercise? = nil,
                      section: ExamSection? = nil, chosen: Int? = nil) {
        let id = questionID
        let existing = try? context.fetch(FetchDescriptor<MistakeRecord>(predicate: #Predicate { $0.questionID == id })).first
        if correct {
            guard let record = existing else { return }
            record.correctStreak += 1
            record.lastAnswered = Date()
            record.updatedAt = Date()
            if record.correctStreak >= 2 { context.delete(record) }
        } else {
            let payload = exercise.flatMap { try? JSONEncoder().encode($0) }.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            let record = existing ?? {
                let created = MistakeRecord(questionID: questionID, section: (section ?? activeSection).rawValue,
                                            kind: kind.rawValue, payload: payload)
                context.insert(created)
                return created
            }()
            record.wrongCount += 1
            record.correctStreak = 0
            record.lastWrongChoice = chosen ?? -1
            record.lastAnswered = Date()
            record.updatedAt = Date()
        }
        save()
    }

    func mistakes() -> [MistakeRecord] {
        _ = revision
        let section = activeSection.rawValue
        let all = (try? context.fetch(FetchDescriptor<MistakeRecord>(sortBy: [SortDescriptor(\.lastAnswered, order: .reverse)]))) ?? []
        return all.filter { $0.section == section }
    }

    /// Kayıttan yeniden sorulabilir soru. Anlama sorusu içerikten okunur.
    func exercise(for mistake: MistakeRecord) -> Exercise? {
        if mistake.kind == ExerciseKind.comprehension.rawValue {
            guard let q = content.questionsByID[mistake.questionID] else { return nil }
            return Exercise(id: q.id, kind: .comprehension, wordID: q.wordID ?? "", prompt: q.text, hint: nil,
                            options: q.options, answerIndex: q.answerIndex, explanation: q.explanation,
                            paragraphID: q.paragraphID)
        }
        return try? JSONDecoder().decode(Exercise.self, from: Data(mistake.payload.utf8))
    }

    func delete(_ mistake: MistakeRecord) {
        context.delete(mistake)
        save()
    }

    func recordExerciseAnswered() {
        updatePlanProgress { $0.exercisesDone += 1 }
    }

    // MARK: - Seviye testi (FR-02)

    func levelTestQuestions(_ section: ExamSection) -> [Question] {
        LevelTest.pickQuestions(from: content.questions(in: section), wordsByID: content.wordsByID)
    }

    func applyLevelResult(_ result: LevelResult, section: ExamSection) {
        let s = sectionSettings(section) ?? {
            let created = SectionSettings(section: section.rawValue)
            context.insert(created)
            return created
        }()
        s.level = result.level.rawValue
        s.levelTestDone = true
        s.updatedAt = Date()
        for word in content.words(in: section) where result.familiarBands.contains(word.band) {
            guard let p = progressRecord(word.id, create: true) else { continue }
            p.srs = SpacedRepetition.markFamiliar(p.srs, today: today)
        }
        save()
        if section == activeSection { rebuildPlan(keepProgress: true) }
    }

    // MARK: - Günlük plan (FR-03)

    private func planKey(_ section: ExamSection) -> String { "dailyPlan.\(section.rawValue)" }

    /// Uygulama öne geldiğinde ve gece yarısında çağrılır.
    func refreshDay() {
        today = .today()
        // Bozulan seri kayda yazılmaz: henüz eşitlenmemiş bir cihaz, diğerindeki seriyi sıfırlamasın.
        // Gösterimde (`streak`) ve plan tamamlanınca güncel değer zaten hesaplanır.
        if let data = UserDefaults.standard.data(forKey: planKey(activeSection)),
           let record = try? JSONDecoder().decode(DailyPlanRecord.self, from: data),
           record.plan.date == today {
            planRecord = record
            plannedExamDay = plannedExamDay ?? examDay
        } else {
            rebuildPlan()
        }
        updateWidget()
        Task { await rescheduleReminders() }
    }

    func rebuildPlan(keepProgress: Bool = false) {
        guard settings.onboardingDone else { planRecord = nil; return }
        let section = activeSection
        let words = content.words(in: section)
        let accessibleWords = accessibleWordIDs(section)
        let accessibleParagraphs = accessibleParagraphIDs(section)
        var readDays: [String: Day] = [:]
        for p in (try? context.fetch(FetchDescriptor<ParagraphProgress>())) ?? [] {
            if let d = p.readOn.flatMap(Day.init(iso:)) { readDays[p.paragraphID] = d }
        }
        let input = PlannerInput(
            today: today, examDate: examDay, section: section,
            words: words.filter { accessibleWords.contains($0.id) },
            paragraphs: content.paragraphs(in: section).filter { accessibleParagraphs.contains($0.id) },
            progress: progressMap(section), paragraphReadDays: readDays)
        var plan = DailyPlanner.makePlan(input)
        var progress = PlanProgress()
        if keepProgress, let old = planRecord, old.plan.date == today, old.plan.section == section {
            progress = old.progress
            // Bugün öğrenilen kelimeler planda kalsın.
            let learnedToday = old.plan.newWordIDs.filter(old.progress.learnedNewWordIDs.contains)
            let quota = max(old.plan.newWordIDs.count, learnedToday.count, plan.isFinalWeek ? 0 : plan.newWordIDs.count)
            plan.newWordIDs = Array((learnedToday + plan.newWordIDs.filter { !learnedToday.contains($0) }).prefix(quota))
            plan.reviewTarget = max(plan.reviewTarget + progress.reviewsDone, old.plan.reviewTarget)
            plan.reviewTarget = min(plan.reviewTarget, DailyPlanner.maxReviews)
            if old.progress.paragraphDone { plan.paragraphID = old.plan.paragraphID }
        }
        planRecord = DailyPlanRecord(plan: plan, progress: progress)
        plannedExamDay = examDay
        persistPlan()
        updateWidget()
    }

    private func persistPlan() {
        guard let record = planRecord, let data = try? JSONEncoder().encode(record) else { return }
        UserDefaults.standard.set(data, forKey: planKey(record.plan.section))
    }

    func updatePlanProgress(_ change: (inout PlanProgress) -> Void) {
        guard var record = planRecord else { return }
        let wasComplete = record.isComplete
        change(&record.progress)
        planRecord = record
        persistPlan()
        if record.isComplete && !wasComplete {
            updateSettings { $0.streak = $0.streak.completing(today: today) }
            ReminderScheduler.cancelToday()
        }
        updateWidget()
    }

    // MARK: - İstatistik (FR-16)

    func statistics(_ section: ExamSection) -> SectionStatistics {
        _ = revision
        let records = ((try? context.fetch(FetchDescriptor<ParagraphProgress>())) ?? []).filter { $0.section == section.rawValue }
        return SectionStatistics.compute(words: content.words(in: section), progress: progressMap(section),
                                         comprehension: records.map { ($0.answeredCount, $0.correctCount) })
    }

    var streak: Int {
        _ = revision
        return settings.streak.refreshed(today: today).count
    }

    // MARK: - Widget ve bildirim

    func updateWidget() {
        guard settings.onboardingDone else { return }
        let wordID = planRecord.flatMap { WidgetSnapshot.pickWordOfDay(from: $0.plan.newWordIDs, day: today) }
            ?? content.words(in: activeSection).first?.id
        let word = wordID.flatMap { content.wordsByID[$0] }
        let snapshot = WidgetSnapshot(
            day: today, examName: examName, examDate: examDay,
            completion: planRecord?.completion ?? 0,
            pendingReviews: DailyPlanner.dueReviewIDs(progress: progressMap(activeSection), today: today).count,
            wordOfDay: word.map {
                WidgetSnapshot.WordOfDay(id: $0.id, word: $0.word, meaning: $0.primaryMeaning,
                                         pattern: $0.patterns.first?.en, patternTr: $0.patterns.first?.tr)
            })
        WidgetBridge.write(snapshot)
    }

    func setReminder(enabled: Bool, hour: Int, minute: Int) {
        updateSettings {
            $0.reminderEnabled = enabled
            $0.reminderHour = hour
            $0.reminderMinute = minute
            $0.updatedAt = Date()
        }
        Task {
            if enabled && !Self.isUITesting { _ = await ReminderScheduler.requestAuthorization() }
            await rescheduleReminders()
        }
    }

    func rescheduleReminders() async {
        await ReminderScheduler.reschedule(enabled: settings.onboardingDone && settings.reminderEnabled,
                                           hour: settings.reminderHour, minute: settings.reminderMinute,
                                           todayComplete: planRecord?.isComplete ?? false,
                                           sectionTitle: activeSection.title)
    }

    // MARK: - Derin bağlantı

    func handle(url: URL) {
        guard let link = DeepLink(url: url) else { return }
        switch link {
        case .today:
            selectedTab = .today
        case .review:
            selectedTab = .today
            showLinkedReview = true
        case .word(let id):
            linkedWord = content.wordsByID[id]
        }
    }

    // MARK: - Kayıt ve eşitleme

    func save() {
        try? context.save()
        revision += 1
    }

    private func scheduleRemoteMerge() {
        dedupeTask?.cancel()
        dedupeTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard let self, !Task.isCancelled else { return }
            self.mergeRemoteChanges()
        }
    }

    /// Başka cihazdan gelen kayıtları işler ve gerekiyorsa günün planını yeniler.
    private func mergeRemoteChanges() {
        let before = settings
        Persistence.deduplicate(context)
        if let merged = Persistence.mergeSettings(context), merged != settings { settings = merged }
        revision += 1
        guard settings.onboardingDone else { return }
        if planRecord?.plan.section != activeSection {
            refreshDay()
        } else if planIsStale {
            rebuildPlan(keepProgress: true)
        } else {
            updateWidget()
        }
        if settings != before { Task { await rescheduleReminders() } }
    }

    /// Plandaki bir yeni kelime başka cihazda öğrenildiyse ya da sınav tarihi değiştiyse plan eskidir.
    private var planIsStale: Bool {
        guard let record = planRecord else { return true }
        if let plannedExamDay, plannedExamDay != examDay { return true }
        let progress = progressMap(record.plan.section)
        return record.plan.newWordIDs.contains { id in
            !record.progress.learnedNewWordIDs.contains(id) && (progress[id]?.status ?? .new) != .new
        }
    }

    // MARK: - Deneme sınavı (FR-37)

    func mockExams(_ section: ExamSection) -> [MockExam] {
        mockExams.filter { $0.section == section }.sorted { $0.order < $1.order }
    }

    func mockExam(id: String) -> MockExam? { mockExams.first { $0.id == id } }

    func isLocked(_ exam: MockExam) -> Bool { !exam.free && !hasPremium }

    private func attempts(examID: String) -> [MockAttempt] {
        _ = revision
        let id = examID
        let all = (try? context.fetch(FetchDescriptor<MockAttempt>(predicate: #Predicate { $0.examID == id }))) ?? []
        return all.sorted { $0.startedAt > $1.startedAt }
    }

    /// Bitmemiş çözüm (varsa).
    func openAttempt(_ exam: MockExam) -> MockAttempt? {
        attempts(examID: exam.id).first { $0.finishedAt == nil }
    }

    /// Bitmiş çözümler, yeniden eskiye.
    func finishedAttempts(_ exam: MockExam) -> [MockAttempt] {
        attempts(examID: exam.id).filter { $0.finishedAt != nil }
    }

    /// Bölümün bütün denemelerindeki bitmiş çözümler, yeniden eskiye.
    func finishedAttempts(in section: ExamSection) -> [(exam: MockExam, attempt: MockAttempt)] {
        mockExams(section)
            .flatMap { exam in finishedAttempts(exam).map { (exam: exam, attempt: $0) } }
            .sorted { ($0.attempt.finishedAt ?? .distantPast) > ($1.attempt.finishedAt ?? .distantPast) }
    }

    func startAttempt(_ exam: MockExam) -> MockAttempt {
        if let open = openAttempt(exam) { return open }
        let attempt = MockAttempt(examID: exam.id, section: exam.section.rawValue)
        context.insert(attempt)
        save()
        return attempt
    }

    func saveAttempt(_ attempt: MockAttempt) {
        attempt.updatedAt = Date()
        save()
    }

    /// Denemeyi bitirir; yanıtlanan sorular yanlışlar listesine işlenir.
    func finish(_ attempt: MockAttempt, exam: MockExam) {
        guard attempt.finishedAt == nil else { return }
        let answers = attempt.answers
        let result = MockExamResult(exam: exam, answers: answers)
        attempt.correctCount = result.correct
        attempt.finishedAt = Date()
        attempt.updatedAt = Date()
        for group in exam.groups {
            for q in group.questions {
                guard let chosen = answers[q.id] else { continue }
                recordAnswer(questionID: q.id, correct: chosen == q.answer, kind: .mock,
                             exercise: mockExercise(q, group: group), section: exam.section, chosen: chosen)
            }
        }
        save()
    }

    func delete(_ attempt: MockAttempt) {
        context.delete(attempt)
        save()
    }

    /// Deneme sorusunu yanlışlar listesinde gösterilecek alıştırmaya çevirir; parça ipucu olarak gelir.
    func mockExercise(_ q: MockQuestion, group: MockGroup) -> Exercise {
        let prompt: String
        if q.prompt.isEmpty {
            prompt = "Parçadaki (\(q.number)) numaralı boşluğa uygun ifade hangisidir?"
        } else {
            prompt = q.prompt
        }
        return Exercise(id: q.id, kind: .mock, wordID: "", prompt: prompt, hint: group.passage,
                        options: q.options, answerIndex: q.answer, explanation: q.explanation)
    }

    // MARK: - Puan isteği (FR-36)

    static let reviewAskedDayKey = "reviewAskedDay"
    static let reviewAskedVersionKey = "reviewAskedVersion"
    static let appStoreReviewURL = URL(string: "https://apps.apple.com/app/id6849805452?action=write-review")!

    var shortVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
    }

    /// Plan az önce tamamlandıysa ve kural izin veriyorsa true döner ve isteği kaydeder.
    func consumeReviewPrompt() -> Bool {
        let defaults = UserDefaults.standard
        let last = defaults.string(forKey: Self.reviewAskedDayKey).flatMap(Day.init(iso:))
        guard ReviewPromptPolicy.shouldAsk(streak: streak, today: today, lastAsked: last,
                                           lastAskedVersion: defaults.string(forKey: Self.reviewAskedVersionKey),
                                           currentVersion: shortVersion) else { return false }
        defaults.set(today.iso, forKey: Self.reviewAskedDayKey)
        defaults.set(shortVersion, forKey: Self.reviewAskedVersionKey)
        return true
    }

    // MARK: - Sürüm bilgisi (FR-19)

    var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    var systemDescription: String {
        "\(UIDevice.current.model) · iOS \(UIDevice.current.systemVersion)"
    }

    func reportURL(kind: ErrorReport.Kind, contentID: String) -> URL? {
        ErrorReport.mailtoURL(kind: kind, contentID: contentID, appVersion: appVersion,
                              contentVersion: content.version, system: systemDescription)
    }
}

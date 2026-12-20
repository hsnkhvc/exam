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
    let purchases: PurchaseManager
    let cloudEnabled: Bool

    var today: Day = .today()
    var settings: UserSettings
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

    var context: ModelContext { container.mainContext }

    /// UI testlerinde sistem izin pencereleri açılmaz.
    static let isUITesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")

    init(container: ModelContainer, cloudEnabled: Bool, content: ContentLibrary, contentError: String?) {
        self.container = container
        self.cloudEnabled = cloudEnabled
        self.content = content
        self.contentError = contentError
        self.purchases = PurchaseManager()
        let ctx = container.mainContext
        Persistence.deduplicate(ctx)
        if let existing = try? ctx.fetch(FetchDescriptor<UserSettings>()).first {
            settings = existing
        } else {
            let s = UserSettings()
            ctx.insert(s)
            try? ctx.save()
            settings = s
        }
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
            settings.activeSection = newValue.rawValue
            settings.updatedAt = Date()
            save()
            rebuildPlan()
        }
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
        settings.activeSection = section.rawValue
        settings.onboardingDone = true
        settings.updatedAt = Date()
        save()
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

    func todayExercises() -> [Exercise] {
        guard let plan = planRecord?.plan, plan.exerciseTarget > 0 else { return [] }
        let words = content.words(in: plan.section)
        let accessible = accessibleWordIDs(plan.section)
        let progress = progressMap(plan.section)
        let newWords = plan.newWordIDs.compactMap { content.wordsByID[$0] }
        let learning = words.filter { accessible.contains($0.id) && progress[$0.id]?.status == .learning }
        let pool = words.filter { accessible.contains($0.id) }
        return ExerciseGenerator.make(count: plan.exerciseTarget, focus: newWords + learning, pool: pool,
                                      seed: "\(plan.date.iso)-\(plan.section.rawValue)")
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
        let refreshed = settings.streakState.refreshed(today: today)
        if refreshed != settings.streakState {
            settings.streakState = refreshed
            save()
        }
        if let data = UserDefaults.standard.data(forKey: planKey(activeSection)),
           let record = try? JSONDecoder().decode(DailyPlanRecord.self, from: data),
           record.plan.date == today {
            planRecord = record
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
            settings.streakState = settings.streakState.completing(today: today)
            save()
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
        return settings.streakState.refreshed(today: today).count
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
        settings.reminderEnabled = enabled
        settings.reminderHour = hour
        settings.reminderMinute = minute
        settings.updatedAt = Date()
        save()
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
            Persistence.deduplicate(self.context)
            if let s = try? self.context.fetch(FetchDescriptor<UserSettings>()).first { self.settings = s }
            self.revision += 1
            self.updateWidget()
        }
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

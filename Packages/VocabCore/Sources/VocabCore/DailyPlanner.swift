import Foundation

/// Bir günün planı (FR-03). Yalnızca cihazda tutulur ve her gün yeniden hesaplanır.
public struct DailyPlan: Codable, Equatable, Sendable {
    public var date: Day
    public var section: ExamSection
    public var newWordIDs: [String]
    public var reviewTarget: Int
    public var paragraphID: String?
    public var exerciseTarget: Int
    /// Son 7 gün: yalnızca tekrar ve paragraf.
    public var isFinalWeek: Bool
    public var daysUntilExam: Int

    public init(date: Day, section: ExamSection, newWordIDs: [String], reviewTarget: Int, paragraphID: String?,
                exerciseTarget: Int, isFinalWeek: Bool, daysUntilExam: Int) {
        self.date = date
        self.section = section
        self.newWordIDs = newWordIDs
        self.reviewTarget = reviewTarget
        self.paragraphID = paragraphID
        self.exerciseTarget = exerciseTarget
        self.isFinalWeek = isFinalWeek
        self.daysUntilExam = daysUntilExam
    }
}

/// Plandaki maddelerin ilerlemesi.
public struct PlanProgress: Codable, Equatable, Sendable {
    public var learnedNewWordIDs: Set<String> = []
    public var reviewsDone: Int = 0
    public var paragraphDone: Bool = false
    public var exercisesDone: Int = 0

    public init() {}
}

public enum PlanItem: String, CaseIterable, Sendable {
    case paragraph, newWords, review, exercises
}

public struct DailyPlanRecord: Codable, Equatable, Sendable {
    public var plan: DailyPlan
    public var progress: PlanProgress

    public init(plan: DailyPlan, progress: PlanProgress = PlanProgress()) {
        self.plan = plan
        self.progress = progress
    }

    public func isDone(_ item: PlanItem) -> Bool {
        switch item {
        case .paragraph: return plan.paragraphID == nil || progress.paragraphDone
        case .newWords: return Set(plan.newWordIDs).isSubset(of: progress.learnedNewWordIDs)
        case .review: return progress.reviewsDone >= plan.reviewTarget
        case .exercises: return plan.exerciseTarget == 0 || progress.exercisesDone >= plan.exerciseTarget
        }
    }

    /// Dört hedefin hepsi bitti mi? (Seri bunun üzerine artar.)
    public var isComplete: Bool { PlanItem.allCases.allSatisfy(isDone) }

    /// 0…1 arası tamamlanma oranı (widget ve Bugün ekranı için).
    public var completion: Double {
        var total = 0.0
        var done = 0.0
        if !plan.newWordIDs.isEmpty {
            total += 1
            done += Double(plan.newWordIDs.filter(progress.learnedNewWordIDs.contains).count) / Double(plan.newWordIDs.count)
        }
        if plan.reviewTarget > 0 {
            total += 1
            done += min(1, Double(progress.reviewsDone) / Double(plan.reviewTarget))
        }
        if plan.paragraphID != nil {
            total += 1
            done += progress.paragraphDone ? 1 : 0
        }
        if plan.exerciseTarget > 0 {
            total += 1
            done += min(1, Double(progress.exercisesDone) / Double(plan.exerciseTarget))
        }
        return total == 0 ? 1 : done / total
    }
}

public struct PlannerInput: Sendable {
    public var today: Day
    public var examDate: Day
    public var section: ExamSection
    /// Bölümün kullanıcıya açık kelimeleri.
    public var words: [Word]
    /// Bölümün kullanıcıya açık paragrafları.
    public var paragraphs: [Paragraph]
    public var progress: [String: SRSState]
    public var paragraphReadDays: [String: Day]

    public init(today: Day, examDate: Day, section: ExamSection, words: [Word], paragraphs: [Paragraph],
                progress: [String: SRSState], paragraphReadDays: [String: Day]) {
        self.today = today
        self.examDate = examDate
        self.section = section
        self.words = words
        self.paragraphs = paragraphs
        self.progress = progress
        self.paragraphReadDays = paragraphReadDays
    }
}

/// Günlük plan hesabı (FR-03, T-11…T-13).
public enum DailyPlanner {
    public static let minNewWords = 5
    public static let maxNewWords = 30
    public static let maxReviews = 50
    public static let finalWeekDays = 7
    public static let exercisesPerDay = 5

    /// Günlük yeni kelime = kalan yeni kelime ÷ (sınava kalan gün − 7), yukarı yuvarlanır, 5…30.
    /// Son 7 günde (ya da sınav geçmişse) 0. Kalan kelimeden fazla verilmez.
    public static func newWordQuota(remainingNew: Int, daysUntilExam: Int) -> Int {
        let studyDays = daysUntilExam - finalWeekDays
        guard remainingNew > 0, studyDays > 0 else { return 0 }
        let raw = Int((Double(remainingNew) / Double(studyDays)).rounded(.up))
        return min(remainingNew, min(maxNewWords, max(minNewWords, raw)))
    }

    /// Plan sırası: önce düşük bant, bant içinde sıklık sırası. Tanıdık bantlar zaten "yeni" olmadığı
    /// için plan, bilinmeyen ilk banttan başlar (T-09, T-10).
    public static func remainingNewWords(_ input: PlannerInput) -> [Word] {
        input.words
            .filter { (input.progress[$0.id] ?? .new).status == .new }
            .sorted { ($0.band.order, $0.rank) < ($1.band.order, $1.rank) }
    }

    /// Bugün vadesi gelen tekrarlar; en çok gecikenden başlar. Sınır 50, fazlası ertesi güne kalır.
    public static func dueReviewIDs(progress: [String: SRSState], today: Day, limit: Int = maxReviews) -> [String] {
        progress
            .filter { $0.value.isDue(on: today) }
            .sorted { lhs, rhs in
                let l = lhs.value.nextReview ?? today, r = rhs.value.nextReview ?? today
                return l == r ? lhs.key < rhs.key : l < r
            }
            .prefix(limit)
            .map(\.key)
    }

    public static func chooseParagraph(_ input: PlannerInput) -> Paragraph? {
        let ordered = input.paragraphs.sorted { $0.order < $1.order }
        if let unread = ordered.first(where: { input.paragraphReadDays[$0.id] == nil }) { return unread }
        // Hepsi okunduysa en uzun süredir okunmayan paragraf tekrar verilir.
        return ordered.min { (input.paragraphReadDays[$0.id] ?? input.today) < (input.paragraphReadDays[$1.id] ?? input.today) }
    }

    public static func makePlan(_ input: PlannerInput) -> DailyPlan {
        let daysLeft = input.today.days(until: input.examDate)
        let remaining = remainingNewWords(input)
        let quota = newWordQuota(remainingNew: remaining.count, daysUntilExam: daysLeft)
        let due = dueReviewIDs(progress: input.progress, today: input.today)
        let finalWeek = daysLeft - finalWeekDays <= 0
        return DailyPlan(
            date: input.today,
            section: input.section,
            newWordIDs: remaining.prefix(quota).map(\.id),
            reviewTarget: min(maxReviews, due.count),
            paragraphID: chooseParagraph(input)?.id,
            exerciseTarget: finalWeek ? 0 : exercisesPerDay,
            isFinalWeek: finalWeek,
            daysUntilExam: daysLeft
        )
    }
}

/// Seri (FR-03, T-13).
public struct StreakState: Codable, Equatable, Sendable {
    public var count: Int
    public var lastCompletedDay: Day?

    public init(count: Int = 0, lastCompletedDay: Day? = nil) {
        self.count = count
        self.lastCompletedDay = lastCompletedDay
    }

    /// Dün ya da bugün tamamlanmadıysa seri sıfırlanır.
    public func refreshed(today: Day) -> StreakState {
        guard let last = lastCompletedDay else { return StreakState(count: 0, lastCompletedDay: nil) }
        if last >= today.adding(days: -1) { return self }
        return StreakState(count: 0, lastCompletedDay: last)
    }

    /// Plan bugün tamamlandığında çağrılır; aynı gün ikinci kez artırmaz.
    public func completing(today: Day) -> StreakState {
        if lastCompletedDay == today { return self }
        let base = refreshed(today: today)
        return StreakState(count: base.count + 1, lastCompletedDay: today)
    }
}

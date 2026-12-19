import Foundation

/// Kelime durumu (veri modeli: yeni / tanıdık / öğreniliyor / öğrenildi).
public enum WordStatus: String, Codable, Sendable {
    case new = "yeni"
    case familiar = "tanidik"
    case learning = "ogreniliyor"
    case learned = "ogrenildi"

    public var title: String {
        switch self {
        case .new: return "Yeni"
        case .familiar: return "Tanıdık"
        case .learning: return "Öğreniliyor"
        case .learned: return "Öğrenildi"
        }
    }
}

/// Tekrar kartındaki üç düğme (FR-07).
public enum ReviewGrade: String, Codable, CaseIterable, Sendable {
    case again = "bilmiyorum"
    case hard = "zor"
    case good = "biliyorum"

    public var title: String {
        switch self {
        case .again: return "Bilmiyorum"
        case .hard: return "Zor"
        case .good: return "Biliyorum"
        }
    }
}

public struct SRSState: Codable, Equatable, Sendable {
    public var status: WordStatus
    /// Aralık basamağı: 0…4 → 1, 3, 7, 14, 30 gün.
    public var stage: Int
    public var nextReview: Day?
    public var wrongCount: Int
    public var isHard: Bool

    public init(status: WordStatus = .new, stage: Int = 0, nextReview: Day? = nil, wrongCount: Int = 0, isHard: Bool = false) {
        self.status = status
        self.stage = stage
        self.nextReview = nextReview
        self.wrongCount = wrongCount
        self.isHard = isHard
    }

    public static let new = SRSState()

    public var intervalDays: Int { SpacedRepetition.intervals[max(0, min(stage, SpacedRepetition.intervals.count - 1))] }

    public var isInReview: Bool { status != .new && nextReview != nil }

    public func isDue(on day: Day) -> Bool {
        guard status != .new, let next = nextReview else { return false }
        return next <= day
    }
}

public struct ReviewOutcome: Equatable, Sendable {
    public var state: SRSState
    /// Bilmiyorum: kart aynı oturumda yeniden gösterilir.
    public var repeatInSession: Bool
    /// Bu değerlendirmeyle kelime zor listesine yeni girdiyse true (FR-09).
    public var becameHard: Bool
}

/// Aralıklı tekrar kuralları (FR-07, FR-09, FR-02, FR-16).
public enum SpacedRepetition {
    public static let intervals = [1, 3, 7, 14, 30]
    /// Seviye testinde bilinen bandın kelimeleri bu basamaktan (14 gün) başlar.
    public static let familiarStage = 3
    /// Tekrarda bu kadar Bilmiyorum denen kelime zor listesine girer.
    public static let hardThreshold = 2
    /// Öğrenildi sayılmak için gereken en kısa aralık (FR-16: 7 gün ve üstü).
    public static let learnedInterval = 7

    /// Yeni kelime ilk kez öğrenildiğinde tekrara girer: ertesi gün.
    public static func introduce(_ state: SRSState, today: Day) -> SRSState {
        var s = state
        s.status = .learning
        s.stage = 0
        s.nextReview = today.adding(days: intervals[0])
        return s
    }

    /// Seviye testinde bilinen bantın kelimeleri: tanıdık, uzun aralıkla.
    public static func markFamiliar(_ state: SRSState, today: Day) -> SRSState {
        guard state.status == .new else { return state }
        var s = state
        s.status = .familiar
        s.stage = familiarStage
        s.nextReview = today.adding(days: intervals[familiarStage])
        return s
    }

    /// - Parameter relearning: kart bu oturumda daha önce Bilmiyorum aldıysa true; o zaman
    ///   Biliyorum/Zor kartı ilk basamakta (yarın) bırakır.
    public static func review(_ state: SRSState, grade: ReviewGrade, today: Day, relearning: Bool = false) -> ReviewOutcome {
        var s = state
        var repeatInSession = false
        var becameHard = false
        let last = intervals.count - 1

        switch grade {
        case .good:
            s.stage = relearning ? 0 : min(s.stage + 1, last)
            s.nextReview = today.adding(days: intervals[s.stage])
        case .hard:
            s.stage = relearning ? 0 : min(s.stage, last)
            s.nextReview = today.adding(days: intervals[s.stage])
        case .again:
            s.stage = 0
            s.nextReview = today
            s.wrongCount += 1
            repeatInSession = true
            if s.wrongCount >= hardThreshold && !s.isHard {
                s.isHard = true
                becameHard = true
            }
        }
        s.status = intervals[s.stage] >= learnedInterval ? .learned : .learning
        return ReviewOutcome(state: s, repeatInSession: repeatInSession, becameHard: becameHard)
    }
}

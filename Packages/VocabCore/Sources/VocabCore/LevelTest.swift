import Foundation

public enum Level: String, Codable, CaseIterable, Sendable {
    case beginner = "baslangic"
    case intermediate = "orta"
    case advanced = "ileri"

    public var title: String {
        switch self {
        case .beginner: return "Başlangıç"
        case .intermediate: return "Orta"
        case .advanced: return "İleri"
        }
    }
}

public struct LevelResult: Equatable, Sendable {
    public var scores: [Band: Double]
    public var familiarBands: Set<Band>
    public var level: Level
}

/// Seviye belirleme testi (FR-02, T-09, T-10).
public enum LevelTest {
    public static let questionsPerBand: [Band: Int] = [.basic: 7, .academic: 7, .field: 6]
    public static let passRatio = 0.7

    /// 7 temel, 7 akademik, 6 alan sorusu; bant içinde içerikteki sırayla.
    public static func pickQuestions(from questions: [Question], wordsByID: [String: Word]) -> [Question] {
        let level = questions.filter { $0.kind == .level }
        var picked: [Question] = []
        for band in Band.allCases {
            let inBand = level.filter { q in q.wordID.flatMap { wordsByID[$0] }?.band == band }
            picked += inBand.prefix(questionsPerBand[band] ?? 0)
        }
        return picked
    }

    /// - Parameter answers: soru kimliği → seçilen şık.
    public static func evaluate(questions: [Question], answers: [String: Int], wordsByID: [String: Word]) -> LevelResult {
        var scores: [Band: Double] = [:]
        var familiar: Set<Band> = []
        for band in Band.allCases {
            let inBand = questions.filter { q in q.wordID.flatMap { wordsByID[$0] }?.band == band }
            guard !inBand.isEmpty else { continue }
            let correct = inBand.filter { answers[$0.id] == $0.answerIndex }.count
            let ratio = Double(correct) / Double(inBand.count)
            scores[band] = ratio
            if ratio >= passRatio { familiar.insert(band) }
        }
        let level: Level
        if !familiar.contains(.basic) {
            level = .beginner
        } else if !familiar.contains(.academic) {
            level = .intermediate
        } else {
            level = .advanced
        }
        return LevelResult(scores: scores, familiarBands: familiar, level: level)
    }

    /// Test atlanırsa Başlangıç (T-09).
    public static let skipped = LevelResult(scores: [:], familiarBands: [], level: .beginner)
}

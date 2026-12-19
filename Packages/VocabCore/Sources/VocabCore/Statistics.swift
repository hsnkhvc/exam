import Foundation

/// İlerleme ve istatistik (FR-16).
public struct SectionStatistics: Equatable, Sendable {
    public var totalWords: Int
    /// Tekrar aralığı 7 gün ve üstü olanlar.
    public var learnedWords: Int
    public var familiarWords: Int
    public var inProgressWords: Int
    public var answeredComprehension: Int
    public var correctComprehension: Int

    /// Bölüm ilerlemesi: öğrenilen + tanıdık kelimelerin bölümdeki kelimelere oranı.
    public var progressRatio: Double {
        totalWords == 0 ? 0 : Double(learnedWords + familiarWords) / Double(totalWords)
    }

    public var comprehensionAccuracy: Double? {
        answeredComprehension == 0 ? nil : Double(correctComprehension) / Double(answeredComprehension)
    }

    public static func compute(words: [Word], progress: [String: SRSState],
                               comprehension: [(answered: Int, correct: Int)]) -> SectionStatistics {
        var learned = 0, familiar = 0, inProgress = 0
        for w in words {
            guard let s = progress[w.id] else { continue }
            switch s.status {
            case .learned: learned += 1
            case .familiar: familiar += 1
            case .learning: inProgress += 1
            case .new: break
            }
        }
        return SectionStatistics(
            totalWords: words.count,
            learnedWords: learned,
            familiarWords: familiar,
            inProgressWords: inProgress,
            answeredComprehension: comprehension.reduce(0) { $0 + $1.answered },
            correctComprehension: comprehension.reduce(0) { $0 + $1.correct }
        )
    }
}

public enum Formatting {
    public static func percent(_ value: Double) -> String {
        "%\(Int((value * 100).rounded()))"
    }
}

import Foundation

/// Bir kelimenin ilerleme kaydı, birleştirme için.
public struct ProgressSnapshot: Equatable, Sendable {
    public var srs: SRSState
    public var isFavorite: Bool
    public var updatedAt: Date

    public init(srs: SRSState, isFavorite: Bool = false, updatedAt: Date) {
        self.srs = srs
        self.isFavorite = isFavorite
        self.updatedAt = updatedAt
    }

    /// Kaydın ne kadar gerçek çalışmaya dayandığı: 0 yeni, 1 seviye testinden tanıdık,
    /// 2 yeni öğrenilmiş ama ilerlememiş, 3 tekrar edilmiş.
    var evidence: Int {
        switch srs.status {
        case .new: return 0
        case .familiar: return 1
        case .learning, .learned: return srs.stage == 0 && srs.wrongCount == 0 ? 2 : 3
        }
    }
}

extension SyncMerge {
    /// Aynı kelimenin ayrı cihazlarda oluşmuş kayıtlarını birleştirir (FR-17).
    ///
    /// Aynı kelime için iki kayıt, ancak yeni cihaz iCloud verisi inmeden kayıt oluşturduysa bulunur. Orada
    /// çözülen seviye testi ya da eklenen favori, daha yeni tarihli olsa da tekrar edilmiş kelimeyi ezmez.
    /// Aynı ölçüde çalışılmış kayıtlarda son güncellenen kazanır. Favori hiçbir durumda kaybolmaz.
    public static func mergeProgress(_ items: [ProgressSnapshot]) -> (keep: Int, value: ProgressSnapshot)? {
        guard let keep = items.indices.max(by: { precedes(items[$0], items[$1]) }) else { return nil }
        var value = items[keep]
        for other in items {
            if other.isFavorite { value.isFavorite = true }
            if other.srs.isHard && other.updatedAt > items[keep].updatedAt { value.srs.isHard = true }
        }
        return (keep, value)
    }

    private static func precedes(_ a: ProgressSnapshot, _ b: ProgressSnapshot) -> Bool {
        if a.evidence != b.evidence { return a.evidence < b.evidence }
        if a.updatedAt != b.updatedAt { return a.updatedAt < b.updatedAt }
        if a.srs.stage != b.srs.stage { return a.srs.stage < b.srs.stage }
        if a.srs.wrongCount != b.srs.wrongCount { return a.srs.wrongCount < b.srs.wrongCount }
        let dayA: String = a.srs.nextReview?.iso ?? ""
        let dayB: String = b.srs.nextReview?.iso ?? ""
        return dayA < dayB
    }
}

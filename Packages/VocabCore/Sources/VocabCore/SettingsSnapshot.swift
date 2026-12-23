import Foundation

/// Kullanıcı ayarları ve seri. Uygulama bu değerle çalışır; iCloud kaydı yalnızca saklama yeridir.
public struct SettingsSnapshot: Equatable, Sendable {
    public var activeSection: String = ""
    public var onboardingDone = false
    public var reminderEnabled = true
    public var reminderHour = 20
    public var reminderMinute = 0
    public var streak = StreakState()
    /// Bölüm, hatırlatma ya da ilk kurulum değiştiğinde güncellenir; seri bu tarihi değiştirmez.
    public var updatedAt: Date

    public init(updatedAt: Date = Date()) { self.updatedAt = updatedAt }
}

extension SyncMerge {
    /// Aynı kullanıcının birden çok ayar kaydını birleştirir (FR-17).
    ///
    /// Yeni kurulan bir cihazın boş kaydı daha yeni tarihli olsa da eski kaydı silemez: ilk kurulumu bitmiş
    /// kayıtlar önce gelir, aralarında son güncellenen kazanır. Seri ayrıca birleştirilir. Sonuç kayıtların
    /// sırasına bağlı değildir; iki cihaz aynı anda birleştirse de aynı kaydı tutar.
    public static func mergeSettings(_ items: [SettingsSnapshot]) -> (keep: Int, value: SettingsSnapshot)? {
        guard let keep = items.indices.max(by: { precedes(items[$0], items[$1]) }) else { return nil }
        var value = items[keep]
        value.streak = mergeStreaks(items.map(\.streak))
        return (keep, value)
    }

    /// Bitişik ya da örtüşen serileri tek seride toplar: iPhone'da dün biten 10 günlük seri ile iPad'de
    /// bugün başlayan 1 günlük seri 11 gün eder.
    public static func mergeStreaks(_ streaks: [StreakState]) -> StreakState {
        var runs: [(last: Day, count: Int)] = []
        for s in streaks {
            if let last = s.lastCompletedDay { runs.append((last: last, count: max(s.count, 0))) }
        }
        runs.sort { a, b in
            if a.last == b.last { return a.count > b.count }
            return a.last > b.last
        }
        guard let latest = runs.first else { return StreakState() }
        var start = latest.last.adding(days: 1 - latest.count)
        for run in runs.dropFirst() where run.count > 0 && run.last >= start.adding(days: -1) {
            start = min(start, run.last.adding(days: 1 - run.count))
        }
        return StreakState(count: start.days(until: latest.last) + 1, lastCompletedDay: latest.last)
    }

    private static func precedes(_ a: SettingsSnapshot, _ b: SettingsSnapshot) -> Bool {
        if a.onboardingDone != b.onboardingDone { return !a.onboardingDone }
        if a.updatedAt != b.updatedAt { return a.updatedAt < b.updatedAt }
        // Tarihler eşitse de seçim cihazdan cihaza değişmesin.
        return tieKey(a) < tieKey(b)
    }

    private static func tieKey(_ s: SettingsSnapshot) -> String {
        let day: String = s.streak.lastCompletedDay?.iso ?? ""
        let count: String = String(format: "%06d", s.streak.count)
        let time: String = String(format: "%02d:%02d", s.reminderHour, s.reminderMinute)
        let parts: [String] = [s.activeSection, day, count, String(s.reminderEnabled), time]
        return parts.joined(separator: "|")
    }
}

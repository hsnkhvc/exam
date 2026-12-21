import Foundation

/// App Store puan isteğinin ne zaman gösterileceği (FR-36).
/// Apple yılda en çok üç kez gösterir; bu kural isteği iyi bir ana denk getirir ve seyrek tutar.
public enum ReviewPromptPolicy {
    /// Puan istemeden önce en az kaç günlük seri gerekir.
    public static let minimumStreak = 3
    /// İki istek arasında en az kaç gün geçer.
    public static let minimumGap = 120

    /// Bugünkü plan az önce tamamlandığında çağrılır.
    /// - Parameters:
    ///   - streak: Tamamlanan plan dahil güncel seri.
    ///   - lastAsked: Son isteğin günü (hiç sorulmadıysa nil).
    ///   - lastAskedVersion: Son isteğin yapıldığı uygulama sürümü.
    public static func shouldAsk(streak: Int, today: Day, lastAsked: Day?, lastAskedVersion: String?,
                                 currentVersion: String) -> Bool {
        guard streak >= minimumStreak else { return false }
        guard let lastAsked else { return true }
        if lastAskedVersion == currentVersion { return false }
        return lastAsked.days(until: today) >= minimumGap
    }
}

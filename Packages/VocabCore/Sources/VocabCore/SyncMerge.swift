import Foundation

/// iCloud eşitlemesinde aynı anahtara sahip kayıtların ayıklanması (FR-17, T-16):
/// kelime bazında son güncellenen kayıt kazanır, kopya kalmaz.
public enum SyncMerge {
    public struct Resolution<T> {
        public var keep: [T]
        public var discard: [T]
    }

    public static func resolve<T>(_ items: [T], key: (T) -> String, updatedAt: (T) -> Date) -> Resolution<T> {
        var winners: [String: T] = [:]
        var losers: [T] = []
        for item in items {
            let k = key(item)
            if let current = winners[k] {
                if updatedAt(item) > updatedAt(current) {
                    losers.append(current)
                    winners[k] = item
                } else {
                    losers.append(item)
                }
            } else {
                winners[k] = item
            }
        }
        return Resolution(keep: Array(winners.values), discard: losers)
    }
}

import Foundation

/// Mağaza ürünleri (FR-18). Kimlikler App Store Connect'teki ürünlerle aynı olmalı.
public enum StoreProductID {
    public static let quarterly = "com.hkahveci.akademikkelime.quarterly"
    public static let lifetime = "com.hkahveci.akademikkelime.lifetime"
    public static let all = [quarterly, lifetime]

    public static func title(_ id: String) -> String {
        switch id {
        case quarterly: return "3 aylık paket"
        case lifetime: return "Ömür boyu"
        default: return id
        }
    }

    public static func durationText(_ id: String) -> String {
        switch id {
        case quarterly: return "90 gün erişim, kendiliğinden yenilenmez"
        case lifetime: return "Tek seferlik ödeme, süresiz erişim"
        default: return ""
        }
    }
}

public struct PurchaseRecord: Codable, Equatable, Sendable {
    public var productID: String
    public var purchaseDate: Date
    public var revoked: Bool

    public init(productID: String, purchaseDate: Date, revoked: Bool = false) {
        self.productID = productID
        self.purchaseDate = purchaseDate
        self.revoked = revoked
    }
}

/// Ücretli erişim kuralları. Satın alım durumu bizde saklanmaz; her açılışta StoreKit'ten okunan
/// kayıtlar buraya verilir.
public enum AccessPolicy {
    public static let quarterDays = 90
    public static let freeWordsPerSection = 100
    public static let freeParagraphsPerSection = 5

    /// 3 aylık paketin bitişi = satın alma + 90 gün. Birden çok satın alımda en geç biten esas alınır.
    public static func quarterlyExpiry(_ records: [PurchaseRecord]) -> Date? {
        records
            .filter { $0.productID == StoreProductID.quarterly && !$0.revoked }
            .map { $0.purchaseDate.addingTimeInterval(TimeInterval(quarterDays) * 86_400) }
            .max()
    }

    public static func hasLifetime(_ records: [PurchaseRecord]) -> Bool {
        records.contains { $0.productID == StoreProductID.lifetime && !$0.revoked }
    }

    public static func hasPremium(_ records: [PurchaseRecord], now: Date) -> Bool {
        if hasLifetime(records) { return true }
        if let expiry = quarterlyExpiry(records) { return now < expiry }
        return false
    }

    /// Ücretsiz kullanımda her bölümün sıklık sırasına göre ilk 100 kelimesi açıktır.
    public static func freeWordIDs(in words: [Word]) -> Set<String> {
        Set(words.sorted { $0.rank < $1.rank }.prefix(freeWordsPerSection).map(\.id))
    }

    /// Ücretsiz kullanımda her bölümün ilk 5 paragrafı açıktır.
    public static func freeParagraphIDs(in paragraphs: [Paragraph]) -> Set<String> {
        Set(paragraphs.sorted { $0.order < $1.order }.prefix(freeParagraphsPerSection).map(\.id))
    }
}

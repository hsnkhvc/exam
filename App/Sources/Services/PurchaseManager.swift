import Foundation
import Observation
import StoreKit
import VocabCore

/// StoreKit 2 ile satın alım ve geri yükleme (FR-18). Satın alım durumu bizde saklanmaz;
/// her açılışta Transaction geçmişinden okunur. Aynı Apple hesabındaki her cihazda giriş gerekmeden açılır.
@MainActor
@Observable
final class PurchaseManager {
    var products: [Product] = []
    /// Ürün listesi en az bir kez istendi mi (boş liste ile "yükleniyor" ayrımı için).
    var productsRequested = false
    var records: [PurchaseRecord] = []
    var isWorking = false
    var message: String?

    @ObservationIgnored private var updatesTask: Task<Void, Never>?

    init() {
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update {
                    await transaction.finish()
                }
                await self?.refresh()
            }
        }
    }

    var hasPremium: Bool { AccessPolicy.hasPremium(records, now: Date()) }
    var hasLifetime: Bool { AccessPolicy.hasLifetime(records) }
    var quarterlyExpiry: Date? { AccessPolicy.quarterlyExpiry(records) }

    var statusText: String {
        if hasLifetime { return "Ömür boyu erişim" }
        if let expiry = quarterlyExpiry {
            let text = expiry.formatted(date: .long, time: .omitted)
            return expiry > Date() ? "3 aylık paket · \(text) tarihine kadar" : "3 aylık paketin süresi \(text) tarihinde doldu"
        }
        return "Ücretsiz kullanım"
    }

    func load() async {
        if products.isEmpty {
            do {
                products = try await Product.products(for: StoreProductID.all).sorted { $0.price < $1.price }
            } catch {
                message = "Ürünler yüklenemedi. İnternet bağlantını kontrol et."
            }
            productsRequested = true
        }
        await refresh()
    }

    func refresh() async {
        var result: [PurchaseRecord] = []
        for await entry in Transaction.all {
            guard case .verified(let t) = entry, StoreProductID.all.contains(t.productID) else { continue }
            result.append(PurchaseRecord(productID: t.productID, purchaseDate: t.purchaseDate, revoked: t.revocationDate != nil))
        }
        records = result
    }

    func purchase(_ product: Product) async {
        isWorking = true
        defer { isWorking = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    await refresh()
                    message = nil
                } else {
                    message = "Satın alım doğrulanamadı."
                }
            case .pending:
                message = "Satın alım onay bekliyor."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = "Satın alım tamamlanamadı: \(error.localizedDescription)"
        }
    }

    func restore() async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await AppStore.sync()
        } catch {
            message = "Geri yükleme tamamlanamadı: \(error.localizedDescription)"
        }
        await refresh()
        if message == nil {
            message = hasPremium ? "Satın alımların geri yüklendi." : "Bu Apple hesabında etkin bir satın alım bulunamadı."
        }
    }
}

import StoreKit
import SwiftUI
import VocabCore

/// Satın alma ekranı: fiyat ve süre bilgisi, geri yükleme düğmesi (FR-18, mağaza gereklilikleri).
struct PaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Bütün kelimeler ve paragraflar").font(.title2.bold())
                        Text("Dört bölümün tüm kelimeleri, kalıpları, paragrafları ve soruları. Ücretsiz kullanımda her bölümün ilk 100 kelimesi ve 5 paragrafı açıktır; seviye testi, günlük plan ve deneme sınavları herkese açıktır.")
                            .foregroundStyle(.secondary)
                        Text(model.contentSummary(model.activeSection))
                            .font(.callout.weight(.semibold))
                    }
                    .padding(.vertical, 4)
                }
                Section {
                    if model.purchases.products.isEmpty {
                        if model.purchases.productsRequested {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Ürünler şu anda yüklenemedi. İnternet bağlantını kontrol edip yeniden dene.")
                                Button("Yeniden dene") { Task { await model.purchases.load() } }
                            }
                        } else {
                            HStack {
                                ProgressView()
                                Text("Ürünler yükleniyor…")
                            }
                        }
                    }
                    ForEach(model.purchases.products, id: \.id) { product in
                        Button {
                            Task {
                                await model.purchases.purchase(product)
                                model.afterPurchasesChanged()
                                if model.hasPremium { dismiss() }
                            }
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(StoreProductID.title(product.id)).font(.headline)
                                    Text(StoreProductID.durationText(product.id)).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(product.displayPrice).font(.headline)
                            }
                        }
                        .disabled(model.purchases.isWorking || model.hasPremium)
                    }
                } footer: {
                    Text("3 aylık paket kendiliğinden yenilenmez; satın alma tarihinden itibaren 90 gün geçerlidir. Satın alım aynı Apple hesabındaki bütün cihazlarında giriş gerekmeden açılır.")
                }
                Section {
                    LabeledContent("Durum", value: model.purchases.statusText)
                    Button("Satın alımları geri yükle") {
                        Task {
                            await model.purchases.restore()
                            model.afterPurchasesChanged()
                        }
                    }
                    if let message = model.purchases.message {
                        Text(message).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section {
                    Link("Gizlilik politikası", destination: LegalLinks.privacy)
                    Link("Kullanım şartları", destination: LegalLinks.terms)
                }
            }
            .navigationTitle("Paketler")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Kapat") { dismiss() } } }
            .task { await model.purchases.load() }
        }
    }
}

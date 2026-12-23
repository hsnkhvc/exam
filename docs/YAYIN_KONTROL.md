# Yayın kontrol listesi (10 Ocak 2027)

İş analizindeki yayın kabul kriterleri ve bu depodaki durumu.

| Madde | Durum |
| --- | --- |
| FR-01 – FR-19 kabul kriterleri | Kod yazıldı; mantık testleri geçiyor. Cihazda elle doğrulama bekliyor (bkz. `GEREKSINIM_ESLEME.md`). |
| T-01 – T-20 iPhone ve iPad'de | Mantık kısmı otomatik; cihaz denemeleri bekliyor. |
| 2.800 kelime, 210 paragraf, 630 anlama, 80 seviye ve 320 deneme sorusu onaylı | Kelimeler, paragraflar ve anlama soruları 4 tur kontrol edildi. Deneme 1 (4 × 80 soru) **koşullu onay** aldı; istenen düzeltmeler yapıldı (`docs/kontrol/onayci-yanitlari-5-tur.md`). **Bekliyor:** değişen satırlar için kısa 5. tur kontrol. |
| Widget Mac olmadan derlendi ve cihazda çalıştı | CI'da cihaz hedefi için imzasız derleniyor. İmzalı derleme ve cihaz denemesi bekliyor. |
| Satın alım ürünleri App Store Connect'te, sandbox testi | İki ürün de (149,99 ₺ ve 349,99 ₺) "Gönderilmeye hazır", inceleme görüntüleri yüklü. İlk sürümle birlikte incelemeye eklenmeli. Sandbox satın alma ve geri yükleme denemesi **bekliyor**. |
| Gizlilik politikası, kullanım şartları, NGSL/NAWL atfı | Atıf Hakkında ekranında. Metinler `legal/` klasöründe ve herkese açık: gizlilik https://claude.ai/artifact/LTv5ffuQEs4H2XZvC65d8r , şartlar https://claude.ai/artifact/CFjJvTuN3zkVNbbg1dpZkV , destek https://claude.ai/artifact/4x3FmxXtMEyDFNGiMQ6bGJ . **Bekliyor:** adreslerin App Store Connect'e yazılması. |
| App Store gizlilik etiketi (App Privacy) | “Veri Toplanmıyor” seçilmeli: sunucu, analiz ve reklam yok; iCloud verisi kullanıcının özel veritabanında; hata bildirimi kullanıcının kendi başlattığı isteğe bağlı e-posta. |
| Mağaza adı, alt başlık, anahtar kelimeler, ekran görüntüleri | Hazır: metinler `docs/MAGAZA_METNI.md`, görüntüler `store/`. App Store Connect'e girilmesi bekliyor. |
| Small Business Program başvurusu | Bekliyor. |
| iCloud (CloudKit) şeması Production'a dağıtıldı | **Bekliyor.** TestFlight ve App Store sürümleri Production ortamını kullanır. Development şeması `cloudkit/schema.ckdb` dosyasından cktool ile içe aktarıldı (`cloudkit-schema.yml`) ve geçerli. CloudKit Console'da "Deploy Schema Changes" ile Production'a gönderilmeli. Önce bütün cihazlar yapı 65'e (ya da sonrasına) **güncellenmeli**: 57 ve öncesi, birleştirme düzeltmelerini içermiyor. Uygulama silinmemeli; şema gönderilmeden önceki ilerleme yalnızca cihazda duruyor. Sonra iki cihazla eşitleme denenmeli. |

## Yer tutucuların değiştirileceği yerler

- `project.yml`: `bundleIdPrefix`, `PRODUCT_BUNDLE_IDENTIFIER`, `DEVELOPMENT_TEAM`, iCloud kapsayıcısı, App Group.
- `Packages/VocabCore/Sources/VocabCore/Access.swift`: `StoreProductID`.
- `Packages/VocabCore/Sources/VocabCore/WidgetSnapshot.swift`: `appGroup`.
- `App/Sources/Persistence/Persistence.swift`: `cloudContainerID`.
- `project.yml` → `aps-environment` yayında `production` olmalı.

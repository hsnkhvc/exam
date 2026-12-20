# Yayın kontrol listesi (10 Ocak 2027)

İş analizindeki yayın kabul kriterleri ve bu depodaki durumu.

| Madde | Durum |
| --- | --- |
| FR-01 – FR-19 kabul kriterleri | Kod yazıldı; mantık testleri geçiyor. Cihazda elle doğrulama bekliyor (bkz. `GEREKSINIM_ESLEME.md`). |
| T-01 – T-20 iPhone ve iPad'de | Mantık kısmı otomatik; cihaz denemeleri bekliyor. |
| 2.800 kelime, 160 paragraf, 480 anlama, 80 seviye sorusu onaylı | **Eksik.** Sağlık: 600/600 kelime, 50/40 paragraf (parti 01–07; her kelime bir paragrafta, onay bekliyor). Fen, Sosyal, YDS: tohum içerik. Toplam 669 kelime, 56 paragraf, 168 anlama, 80 taslak seviye sorusu; hiçbiri onaylı değil. |
| Widget Mac olmadan derlendi ve cihazda çalıştı | CI'da cihaz hedefi için imzasız derleniyor. İmzalı derleme ve cihaz denemesi bekliyor. |
| Satın alım ürünleri App Store Connect'te, sandbox testi | Ürün kimlikleri kodda yer tutucu. `App/Products.storekit` yerel test için hazır. |
| Gizlilik politikası, kullanım şartları, NGSL/NAWL atfı | Atıf Hakkında ekranında. Politika ve şart sayfaları yazılıp `LegalLinks` güncellenmeli. |
| Mağaza adı, alt başlık, anahtar kelimeler, ekran görüntüleri | Bekliyor (uygulama adı açık soru). |
| Small Business Program başvurusu | Bekliyor. |

## Yer tutucuların değiştirileceği yerler

- `project.yml`: `bundleIdPrefix`, `PRODUCT_BUNDLE_IDENTIFIER`, `DEVELOPMENT_TEAM`, iCloud kapsayıcısı, App Group.
- `Packages/VocabCore/Sources/VocabCore/Access.swift`: `StoreProductID`.
- `Packages/VocabCore/Sources/VocabCore/WidgetSnapshot.swift`: `appGroup`.
- `App/Sources/Persistence/Persistence.swift`: `cloudContainerID`.
- `Packages/VocabCore/Sources/VocabCore/ErrorReport.swift`: `recipient`.
- `App/Sources/Views/Settings/SettingsView.swift`: `LegalLinks`.
- `project.yml` → `aps-environment` yayında `production` olmalı.

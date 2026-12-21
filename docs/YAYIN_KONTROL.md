# Yayın kontrol listesi (10 Ocak 2027)

İş analizindeki yayın kabul kriterleri ve bu depodaki durumu.

| Madde | Durum |
| --- | --- |
| FR-01 – FR-19 kabul kriterleri | Kod yazıldı; mantık testleri geçiyor. Cihazda elle doğrulama bekliyor (bkz. `GEREKSINIM_ESLEME.md`). |
| T-01 – T-20 iPhone ve iPad'de | Mantık kısmı otomatik; cihaz denemeleri bekliyor. |
| 2.800 kelime, 160 paragraf, 480 anlama, 80 seviye sorusu onaylı | **Yazıldı, onay bekliyor.** Sağlık 600 kelime / 50 paragraf, Fen 600 / 45, Sosyal 600 / 45, YDS 1.000 / 70. Toplam 2.800 kelime, 210 paragraf, 630 anlama, 80 taslak seviye sorusu; hiçbiri henüz kontrolcü onaylı değil. |
| Widget Mac olmadan derlendi ve cihazda çalıştı | CI'da cihaz hedefi için imzasız derleniyor. İmzalı derleme ve cihaz denemesi bekliyor. |
| Satın alım ürünleri App Store Connect'te, sandbox testi | Ürün kimlikleri kodda yer tutucu. `App/Products.storekit` yerel test için hazır. |
| Gizlilik politikası, kullanım şartları, NGSL/NAWL atfı | Atıf Hakkında ekranında. Metinler `legal/gizlilik.html` ve `legal/kullanim-sartlari.html` dosyalarında hazır; `{{GELISTIRICI}}` ve `{{EPOSTA}}` doldurulup herkese açık bir adreste yayımlanmalı, sonra `LegalLinks`, App Store Connect'teki gizlilik politikası adresi ve açıklamadaki kullanım şartları bağlantısı güncellenmeli. |
| App Store gizlilik etiketi (App Privacy) | “Veri Toplanmıyor” seçilmeli: sunucu, analiz ve reklam yok; iCloud verisi kullanıcının özel veritabanında; hata bildirimi kullanıcının kendi başlattığı isteğe bağlı e-posta. |
| Mağaza adı, alt başlık, anahtar kelimeler, ekran görüntüleri | Bekliyor (uygulama adı açık soru). |
| Small Business Program başvurusu | Bekliyor. |
| iCloud (CloudKit) şeması Production'a dağıtıldı | **Bekliyor.** TestFlight ve App Store sürümleri Production ortamını kullanır. CloudKit Console'da (iCloud.com.hkahveci.akademikkelime) Development şemasındaki kayıt türleri (WordProgress, PersonalWord, ParagraphProgress, UserSettings, SectionSettings, MistakeRecord) ve yeni alanlar (PersonalWord.context, contextTranslation) "Deploy Schema Changes" ile Production'a gönderilmeli. Gönderilmezse uygulama çalışır ama bu kayıtlar cihazlar arasında eşitlenmez. |

## Yer tutucuların değiştirileceği yerler

- `project.yml`: `bundleIdPrefix`, `PRODUCT_BUNDLE_IDENTIFIER`, `DEVELOPMENT_TEAM`, iCloud kapsayıcısı, App Group.
- `Packages/VocabCore/Sources/VocabCore/Access.swift`: `StoreProductID`.
- `Packages/VocabCore/Sources/VocabCore/WidgetSnapshot.swift`: `appGroup`.
- `App/Sources/Persistence/Persistence.swift`: `cloudContainerID`.
- `Packages/VocabCore/Sources/VocabCore/ErrorReport.swift`: `recipient`.
- `App/Sources/Views/Settings/SettingsView.swift`: `LegalLinks`.
- `project.yml` → `aps-environment` yayında `production` olmalı.

# Yayın kontrol listesi (10 Ocak 2027)

İş analizindeki yayın kabul kriterleri ve bu depodaki durumu.

| Madde | Durum |
| --- | --- |
| FR-01 – FR-19 kabul kriterleri | Kod yazıldı; mantık testleri geçiyor. Cihazda elle doğrulama bekliyor (bkz. `GEREKSINIM_ESLEME.md`). |
| T-01 – T-20 iPhone ve iPad'de | Mantık kısmı otomatik; cihaz denemeleri bekliyor. |
| 2.800 kelime, 160 paragraf, 480 anlama, 80 seviye sorusu onaylı | **Yazıldı, onay bekliyor.** Sağlık 600 kelime / 50 paragraf, Fen 600 / 45, Sosyal 600 / 45, YDS 1.000 / 70. Toplam 2.800 kelime, 210 paragraf, 630 anlama, 80 taslak seviye sorusu; hiçbiri henüz kontrolcü onaylı değil. |
| Widget Mac olmadan derlendi ve cihazda çalıştı | CI'da cihaz hedefi için imzasız derleniyor. İmzalı derleme ve cihaz denemesi bekliyor. |
| Satın alım ürünleri App Store Connect'te, sandbox testi | Ürün kimlikleri kodda yer tutucu. `App/Products.storekit` yerel test için hazır. |
| Gizlilik politikası, kullanım şartları, NGSL/NAWL atfı | Atıf Hakkında ekranında. Metinler `legal/` klasöründe ve şu adreslerde: gizlilik https://claude.ai/artifact/LTv5ffuQEs4H2XZvC65d8r , şartlar https://claude.ai/artifact/CFjJvTuN3zkVNbbg1dpZkV . `LegalLinks` güncellendi. **Bekliyor:** iki sayfanın claude.ai üzerinde herkese açık (public link) paylaşılması; gizlilik adresinin App Store Connect > Uygulama Gizliliği alanına, şartlar adresinin uygulama açıklamasına (ya da Lisans Sözleşmesi alanına) yazılması. |
| App Store gizlilik etiketi (App Privacy) | “Veri Toplanmıyor” seçilmeli: sunucu, analiz ve reklam yok; iCloud verisi kullanıcının özel veritabanında; hata bildirimi kullanıcının kendi başlattığı isteğe bağlı e-posta. |
| Mağaza adı, alt başlık, anahtar kelimeler, ekran görüntüleri | Bekliyor (uygulama adı açık soru). |
| Small Business Program başvurusu | Bekliyor. |
| iCloud (CloudKit) şeması Production'a dağıtıldı | **Bekliyor.** TestFlight ve App Store sürümleri Production ortamını kullanır. CloudKit Console'da (iCloud.com.hkahveci.akademikkelime) Development şemasındaki kayıt türleri (WordProgress, PersonalWord, ParagraphProgress, UserSettings, SectionSettings, MistakeRecord, MockAttempt) ve yeni alanlar (PersonalWord.context, contextTranslation, MistakeRecord.lastWrongChoice) "Deploy Schema Changes" ile Production'a gönderilmeli. Development şeması boşsa commit mesajında `[testflight] [icloud-dev]` olan tek seferlik yapı TestFlight'tan kurulup iCloud açık bir cihazda bir kez açılır; şemayı o oluşturur. **Bu yapı App Store'a gönderilmez**; incelemeye her zaman ondan sonraki normal yapı gönderilir. Gönderilmezse uygulama çalışır ama bu kayıtlar cihazlar arasında eşitlenmez. |

## Yer tutucuların değiştirileceği yerler

- `project.yml`: `bundleIdPrefix`, `PRODUCT_BUNDLE_IDENTIFIER`, `DEVELOPMENT_TEAM`, iCloud kapsayıcısı, App Group.
- `Packages/VocabCore/Sources/VocabCore/Access.swift`: `StoreProductID`.
- `Packages/VocabCore/Sources/VocabCore/WidgetSnapshot.swift`: `appGroup`.
- `App/Sources/Persistence/Persistence.swift`: `cloudContainerID`.
- `project.yml` → `aps-environment` yayında `production` olmalı.

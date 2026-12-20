# Akademik Kelime (çalışma adı)

YDS ve YÖKDİL adayları için akademik kelime ve okuma uygulaması (iPhone ve iPad, iOS 17+).
Her gün kısa bir akademik paragraf: **Oku → Keşfet → Anla → Test et → Tekrar et.**
Hesap yok, reklam yok, içerik tamamen çevrimdışı; ilerleme iCloud ile eşitlenir.

İş analizi: [`docs/is-analizi.md`](docs/is-analizi.md) · Gereksinim/test eşlemesi: [`docs/GEREKSINIM_ESLEME.md`](docs/GEREKSINIM_ESLEME.md) · Yayın kontrolü: [`docs/YAYIN_KONTROL.md`](docs/YAYIN_KONTROL.md)

## Ekran görüntüleri

CI'daki UI testinin (iOS 26.2 simülatörü) çektiği görüntüler; içerik tohum içeriktir.

![Açılış, seviye testi, Bugün, okuma](docs/ekran-goruntuleri/iphone-1.jpg)
![Kelime paneli, kart, anlama, yeni kelime, alıştırma, listeler](docs/ekran-goruntuleri/iphone-2.jpg)
![İlerleme, ayarlar, paketler](docs/ekran-goruntuleri/iphone-3.jpg)
![iPad](docs/ekran-goruntuleri/ipad.jpg)

## Yapı

| Klasör | İçerik |
| --- | --- |
| `Packages/VocabCore` | Platformdan bağımsız iş mantığı (Swift paketi): günlük plan, aralıklı tekrar, seviye testi, alıştırma üretimi, ücretsiz/ücretli erişim, eşitleme birleştirme, fotoğraf metni işleme, içerik doğrulayıcı. Linux'ta da derlenir ve test edilir. |
| `App/Sources` | SwiftUI uygulaması: SwiftData (CloudKit) modelleri, `AppModel`, StoreKit 2, bildirim, Vision/NaturalLanguage/Translation, ekranlar. |
| `Widget/Sources` | WidgetKit uzantısı (küçük ve orta boy). |
| `Content` | Uygulamayla gelen salt okunur içerik: bölüm başına bir JSON (`saglik`, `fen`, `sosyal`, `yds`). |
| `tools` | İçerik araçları: parti ekleme ve onay listesi (`add_batch.py`), onay listelerini yeniden üretme (`regenerate_review_sheets.py`), seviye testi taslak soruları. |
| `icerik-partileri` | Yazıldığı haliyle içerik partileri (kayıt amaçlı; asıl içerik `Content/`). |
| `docs/kontrol` | Kontrolcüler için parti onay listeleri. |
| `project.yml` | XcodeGen proje tanımı (`.xcodeproj` depoda tutulmaz). |

## Mac olmadan derleme

Mac olmadığı için derleme GitHub Actions'ta yapılır (`.github/workflows/ci.yml`):

1. **Linux:** `VocabCore` testleri ve içerik doğrulama (`swift test`).
2. **macOS 15 / Xcode 16:** `xcodegen generate`, ardından uygulama + widget hem simülatör hem cihaz (`generic/platform=iOS`) için imzasız derlenir; paket içinde `Content/` ve widget uzantısının bulunduğu kontrol edilir.
3. **UI duman testi** (`UITests/SmokeTests.swift`): iPhone ve iPad simülatöründe açılış → Bugün → paragraf → kelime paneli/kartı → anlama soruları → yeni kelime → alıştırma → sekmeler → paketler ve ayrıca seviye testi akışı. Ekran görüntüleri artefakt olarak yüklenir; ayrıca `ci_scripts/print_test_results.py` hata özetini ve küçültülmüş görüntüleri iş günlüğüne yazar.

Cihaza yükleme ve App Store'a gönderim imza gerektirir. Bunun için iki yol var:
- **Xcode Cloud** (App Store Connect üzerinden, Mac gerektirmez) — `project.yml`'den üretilen projeyi kullanmak için `ci_scripts/ci_post_clone.sh` ile `xcodegen generate` çalıştırılır.
- **GitHub Actions + imza sırları** — dağıtım sertifikası ve profil sırlara eklenip `xcodebuild archive` / `altool` adımı eklenir.

Yerelde (Mac'te) çalışmak için: `brew install xcodegen && xcodegen generate && open AkademikKelime.xcodeproj`.

## Çekirdek testleri yerelde

```bash
cd Packages/VocabCore && swift test
# Swift kurulu değilse:
docker run --rm -v "$PWD":/src -w /src/Packages/VocabCore swift:5.10-jammy swift test
```

## İçerik

Her bölüm dosyası `version`, `section`, `words`, `paragraphs`, `questions` alanlarını içerir. Kurallar
(`ContentValidator`, testlerde otomatik çalışır):

- Kimlikler kalıcıdır ve bütün dosyalarda tekildir; düzeltmede kimlik değişmez.
- Her kelimede 1–2 kalıp, örnek cümle (kelime cümlede geçmeli) ve Türkçe çeviri; paragraf + örnek + kalıplar en az 3 bağlam.
- Paragraf 80–120 kelime, 10–15 hedef kelime (öneri), cümle cümle çeviri, tam olarak 3 soru (ana fikir, çıkarım, bağlam).
- Sorular 5 şıklı, Türkçe açıklamalı; bağlam sorusu paragraftaki bir hedef kelimeye bağlı.
- Seviye testi için her bölümde 7 temel, 7 akademik, 6 alan sorusu.
- Her kayıtta `approved` alanı kontrolcü onayını tutar; yayın öncesi `ContentValidator.validate(_, requireApproval: true)` hatasız olmalı.

İçerik partilerle eklenir:

1. Parti `icerik-partileri/<bölüm>-<no>.json` dosyasına kimliksiz olarak yazılır (biçim `tools/add_batch.py` içinde).
2. `python3 tools/add_batch.py icerik-partileri/<bölüm>-<no>.json` kalıcı kimlikleri ve sıklık sırasını verir, şıkları karıştırır,
   kelime–paragraf bağlantılarını kurar ve kontrolcü için `docs/kontrol/<bölüm>-parti-<no>.md` onay listesini üretir.
3. `python3 tools/link_top_words.py <bölüm>` en sık 40 kelimeyi metninde geçtikleri ikinci bir paragrafa bağlar.
4. İçerik elle düzeltildikten sonra `python3 tools/regenerate_review_sheets.py` bütün onay listelerini JSON'dan yeniden üretir;
   hiçbir partide olmayan tohum kayıtlar ve seviye testi soruları `<bölüm>-parti-00.md` listesine yazılır.
5. `swift test` (ya da CI) bütün kuralları denetler.
6. Kontrolcünün onayladığı kayıtlar `"approved": true` yapılır.

Seviye testi taslak soruları: `python3 tools/generate_level_questions.py` (onaylanmış soruları korur).

Depodaki içerik dört bölümde de hedef sayıya ulaştı: **YÖKDİL Sağlık** 600 kelime, 50 paragraf, 150 anlama sorusu (parti 00–07);
**YÖKDİL Fen** 600 kelime, 43 paragraf, 129 anlama (parti 00–06); **YÖKDİL Sosyal** 600 kelime, 44 paragraf, 132 anlama (parti 00–07);
**Genel YDS** 1.000 kelime, 40 paragraf, 120 anlama (parti 00–06; 554 kelime paragrafta geçiyor, kalanlar örnek cümle ve iki kalıpla).
Her bölümde 20 seviye sorusu var. Toplam 2.800 kelime / 177 paragraf / 531 anlama / 80 seviye sorusu (hedef 2.800 / 160 / 480 / 80);
ve henüz hiçbir kayıt kontrolcü onayından geçmemiştir.

## Yer tutucular (yayından önce değişmeli)

- Paket kimliği `com.hkahveci.akademikkelime`, iCloud kapsayıcısı, App Group ve ürün kimlikleri (`StoreProductID`).
- Hata bildirimi adresi (`ErrorReport.recipient`), gizlilik ve kullanım şartları adresleri (`LegalLinks`).
- Uygulama adı ve simgesi (açık soru).

## TestFlight'a yükleme

`.github/workflows/testflight.yml` Mac ve kayıtlı cihaz olmadan imzalar ve yükler:

1. App Store Connect API ekip anahtarıyla (Admin; Key ID ve Issuer ID iş akışında, `.p8` metni `ASC_KEY_P8` gizli bilgisinde) giriş yapılır.
2. `ci_scripts/asc_signing.py setup` geçici bir dağıtım sertifikası ve iki App Store profili oluşturur.
3. Xcode 26 ile arşivlenir, `xcodebuild -exportArchive` ile App Store Connect'e yüklenir. Derleme numarası `run_number + 1`.
4. `asc_signing.py cleanup` profilleri siler, sertifikayı iptal eder.

Başlatmak için commit mesajına `[testflight]` yazın ya da (iş akışı varsayılan dalda olunca) Actions → TestFlight → Run workflow.

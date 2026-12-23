# Gereksinim ve test eşlemesi

Her işlevin nerede uygulandığı ve otomatik testle doğrulanan kısmı. "Cihazda" sütunu, yayın öncesi
iPhone ve iPad'de elle denenmesi gerekenleri gösterir.

## Fonksiyonel gereksinimler

| ID | Uygulama | Otomatik test |
| --- | --- | --- |
| FR-01 Bölüm ve sınav seçimi | `OnboardingView`, `ExamPickerView`, `SectionSetupView`, `SectionSettings` (bölüm başına), `ExamCalendar` | `DayTests` |
| FR-02 Seviye testi | `LevelTest` (7/7/6, %70 eşiği, Başlangıç/Orta/İleri, atlama), `LevelTestView`, `AppModel.applyLevelResult` (tanıdık → 14 gün) | `LevelTestTests` |
| FR-03 Günlük plan | `DailyPlanner` (formül, 5–30, son 7 gün, 50 tekrar), `StreakState`, `AppModel.refreshDay` (gece yarısı), `TodayView` | `PlannerTests` |
| FR-04 Okuma | `ReadingView` (işaretli kelime → alt panel, uzun basış → çeviri), `Highlighter` | `TextProcessingTests.testHighlighter` |
| FR-05 Anlama soruları | `ComprehensionView` (5 şık, açıklama, bağlam yanlışı → zor) | `ContentTests` (yapı) |
| FR-06 Kelime kartı | `WordCardView` | — |
| FR-07 Aralıklı tekrar | `SpacedRepetition` (1-3-7-14-30), `ReviewView` (Bilmiyorum aynı oturumda tekrar) | `SpacedRepetitionTests` |
| FR-08 Alıştırma | `ExerciseGenerator` (boşluk doldurma, eş anlam, aynı tür çeldirici), `ExerciseView` | `ExerciseTests` |
| FR-09 Favori ve zor | `WordProgress.isFavorite/isHard`, iki Bilmiyorum → zor, `ListStudyView` | `SpacedRepetitionTests.testTwoAgainsMakeHard` |
| FR-10 Telaffuz | `Speaker` (AVSpeechSynthesizer, en-US) | — |
| FR-11 Fotoğraftan kelime | `TextRecognizer` (Vision, NaturalLanguage), `TextProcessing`, `Lemmatizer`, `PhotoWordView`, `AddWordSheet` (iOS 18 / 17.4 / eski) | `TextProcessingTests` |
| FR-11b Paragraftan kelime | `ReadingView` (hedef dışı kelimeler dokunulabilir), `Highlighter.otherWords`, `AddWordSheet` (geçtiği cümleyle), `PersonalWord.context` | `TextProcessingTests.testOtherWordsSkipTargets`, UI testi 05b |
| FR-12 Çevrimdışı | İçerik `Content/` klasöründe pakette; ağ yalnızca iCloud, StoreKit, çeviri dil paketi için | CI: paket içeriği kontrolü |
| FR-13 Geri sayım | `Countdown`, `TodayView` (sınav geçti uyarısı) | `DayTests.testCountdown` |
| FR-14 Widget | `Widget/Sources/PlanWidget.swift`, `WidgetSnapshot`, `WidgetBridge`, `DeepLink` | `AccessAndSyncTests` |
| FR-15 Hatırlatma | `ReminderScheduler` (gün gün bildirim, plan bitince bugünkü iptal), varsayılan 20:00 | — |
| FR-16 İstatistik | `SectionStatistics`, `StatsView` (deneme sonuçları dâhil) | UI testi 13 |
| FR-17 iCloud | `Persistence.makeContainer` (CloudKit özel veritabanı / yerel), `Persistence.deduplicate` + `SyncMerge`; ayarlar ve seri `Persistence.mergeSettings` + `SettingsSnapshot`, `AppModel.mergeRemoteChanges` | `AccessAndSyncTests` (`testLastWriterWins`, `testNewDeviceDoesNotEraseSettings`, `testBothDevicesOnboardedKeepNewestChoiceAndStreak`, `testLevelTestOnNewDeviceKeepsStudiedProgress`, `testStreakMerge`), UI testi 29–30 |
| FR-18 Satın alım | `PurchaseManager` (StoreKit 2, `Transaction.all`, `AppStore.sync`), `AccessPolicy` (90 gün, 100 kelime / 5 paragraf), `PaywallView`, `App/Products.storekit` | `AccessAndSyncTests` |
| FR-19 Hata bildirimi | `ErrorReport` (mailto: içerik kimliği, uygulama ve içerik sürümü), `ReportButton` | `AccessAndSyncTests.testErrorReportContainsIDs` |
| FR-20 Çeviri soruları | `PracticeGenerator.translations`, `AppModel.practiceExercises`, `todayExercises`, `ExerciseCard` (paragraf bağlantısı) | `PracticeTests.testTranslationsUseReadParagraphsAndSimilarLengths`, `testNoTranslationsWithoutReadParagraphs` |
| FR-21 Bağlaç boşluğu | `ConnectorCatalog`, `PracticeGenerator.connectors` | `PracticeTests.testConnectorExercises`, `testConnectorHitsPreferLongerForms`, `testSentenceInitialConnectorShowsPreviousSentence`, UI testi 16 |
| FR-22 Edat ve kalıp | `PracticeGenerator.prepositionItems`, `prepositionExercises`, `prepositionExclusions`, Ayarlar > Alıştırma | `PracticeTests.testPrepositionItemsExcludeAmbiguousAndInfinitives`, `testPrepositionExercises` |
| FR-24 Yanlışlarım | `MistakeRecord`, `AppModel.recordAnswer` / `mistakes` / `exercise(for:)`, `WordListsView` (Yanlış), `PracticeSessionView` | UI testi 12b |
| FR-36 Puan isteği | `ReviewPromptPolicy`, `AppModel.consumeReviewPrompt`, `TodayView` (`requestReview`), Ayarlar > Uygulamayı puanla | `ReviewPromptTests` |
| FR-37 Deneme sınavı | `MockExam`, `MockExamFormat`, `MockExamResult`, `MockExamValidator`, `tools/build_mock.py`, `Content/deneme/*.json`, `MockAttempt`, `MockExamViews.swift` | `MockExamTests`, UI testi (deneme adımı) |
| FR-34 Kilitli içeriği gösterme | `ParagraphListView`, `ReadingView.lockedPreview`, `LockedContentView(section:)`, `AppModel.contentSummary` | UI testi 17–18 |

## Test senaryoları

| ID | Otomatik (mantık) | Cihazda doğrulanacak |
| --- | --- | --- |
| T-01 | `testLemmas` | NaturalLanguage kökü, düzeltme alanı |
| T-02 | `testHyphenatedLineBreak` | Gerçek fotoğraf |
| T-03 | — | "Daha net bir fotoğraf dene" mesajı |
| T-04 | `testProperNounsAndAbbreviations` | Çeviri düğmesi gizli, anlam boş kaydedilebilir |
| T-05 | `testTurkishTextRejected` | Mesaj |
| T-06 | `testLibraryLookups` | Kart açılır, çeviri çağrılmaz |
| T-07 | — | iOS 18 / 17.4 / 17.0 cihaz veya simülatör |
| T-08 | — | İzin reddi, Ayarlar düğmesi |
| T-09 | `testSkippedTestStartsWithBasicBand`, `testSkipped` | |
| T-10 | `testFamiliarBasicStartsAcademic`, `testBasicFullAcademicHalf` | |
| T-11 | `testQuotaFormula`, `testSixtyDaysSixHundredWords` | |
| T-12 | `testFinalWeekNoNewWords` | |
| T-13 | `testMissedDaysRedistributeAndCapReviews`, `testStreak` | |
| T-14 | `testCountdown` | Uyarı ve sınav seçimi |
| T-15 | — | Uçak modu |
| T-16 | `testLastWriterWins`, `testNewDeviceDoesNotEraseSettings`, `testStreakMerge` | İki cihaz, çevrimdışı |
| T-17 | — | Sandbox hesabı, ikinci cihaz |
| T-18 | `testQuarterlyExpiresAfterNinetyDays` | StoreKit test dosyasında zaman hızlandırma |
| T-19 | `testWidgetSnapshotStaleCompletion` | Widget ve bildirim |
| T-20 | — | 200 ms panel, doğru cümle çevirisi |

## Uygulama kararları (analizde açık bırakılan ayrıntılar)

- **Tanıdık kelimeler** 14 günlük basamaktan başlar; "öğrenildi" sayılmaları için ilk tekrarlarında Biliyorum almaları gerekir (FR-16 sayısını şişirmemek için).
- **Bilmiyorum** denen kart aynı oturumda yeniden gösterilir; o tekrar Biliyorum/Zor alırsa ertesi güne kurulur. Plandaki tekrar sayısına her kart bir kez sayılır.
- **Seviye etiketi:** temel bant geçilmediyse Başlangıç, temel geçildi akademik geçilmediyse Orta, ikisi de geçildiyse İleri.
- **Ücretsiz 100 kelime** sıklık sırasına göre ilk 100'dür; ücretsiz kullanıcının planı yalnızca açık kelimelerden hesaplanır.
- **3 aylık paket** birden fazla alınırsa en geç biten esas alınır.
- **Alıştırma şıkları** kök biçimindedir; cümlede çekimli biçim geçiyorsa soru altında belirtilir.
- **Alıştırma çeldiricileri** hedef kelimenin eş anlamlısı olamaz ve onunla ortak bir Türkçe anlam taşıyamaz (iki doğru cevabı önlemek için). Otomatik üretim yine de anlamca yakın, dilbilgisi olarak uyan bir çeldirici seçebilir (ör. "can _____ quality of life" sorusunda "affect"); bu sınırlama bilinen bir risk.
- **Liste çalışması** (favori, zor, kişisel) tekrar takvimini değiştirmez.
- **Ayarların birleştirilmesi:** ayar kaydı ilk kurulum bitmeden oluşturulmaz. Birden çok kayıt varsa kurulumu bitmiş ve en son değiştirilmiş olan kalır; bitişik ya da örtüşen seriler toplanır. Bozulan seri kayda yazılmaz, yalnızca gösterimde sıfırlanır.
- **Kelime kayıtlarının birleştirilmesi:** aynı kelimenin iki kaydı varsa daha çok çalışılmış olan kalır (tekrar edilmiş > yeni öğrenilmiş > seviye testinden tanıdık > yeni); eşitlikte son güncellenen. Favori korunur.
- **Şık uzunluğu:** doğru şık soruların en çok %30'unda tek başına en uzun şık olabilir (rastgele beklenti %20). Testler denetler; ölçüm `tools/length_bias.py`.
- **Bölüm ilerlemesi yüzdesi** = (öğrenildi + tanıdık) ÷ bölümdeki kelime.

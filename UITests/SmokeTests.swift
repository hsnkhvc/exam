import XCTest

/// Ana akışın simülatörde uçtan uca çalıştığını doğrular ve ekran görüntüsü alır.
final class SmokeTests: XCTestCase {
    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += ["-uiTesting", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        app.launch()
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tap(_ element: XCUIElement, _ message: String, timeout: TimeInterval = 10) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), message)
        element.tap()
    }

    /// Uygulama yeni açılırken ilk dokunuş kaçabilir: beklenen öğe görünene kadar en çok üç kez dener.
    private func tap(_ element: XCUIElement, until next: XCUIElement, _ message: String) {
        for _ in 0..<3 {
            XCTAssertTrue(element.waitForExistence(timeout: 10), message)
            element.tap()
            if next.waitForExistence(timeout: 5) { return }
        }
        XCTFail("\(message): sonraki ekran açılmadı")
    }

    /// iPhone'da alt sekme çubuğu, iOS 26 iPad'de üstteki sekme seçici.
    private func tab(_ name: String) -> XCUIElement {
        let bar = app.tabBars.buttons[name]
        return bar.exists ? bar : app.buttons.matching(identifier: name).firstMatch
    }

    private func onboardWithSkippedTest() {
        shot("01-karsilama")
        let health = app.buttons.containing(NSPredicate(format: "label CONTAINS 'YÖKDİL Sağlık'")).firstMatch
        tap(app.buttons["Başla"], until: health, "Karşılama ekranı")
        shot("02-bolum")
        let exam = app.buttons.containing(NSPredicate(format: "label CONTAINS 'YÖKDİL/1 2027'")).firstMatch
        tap(health, until: exam, "Bölüm listesi")
        shot("03-sinav")
        tap(exam, "Sınav listesi")
        tap(app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'Testi atla'")).firstMatch, "Seviye testi girişi")
    }

    func testDailyFlow() throws {
        onboardWithSkippedTest()

        // Bugün ekranı: geri sayım ve plan (FR-03, FR-13).
        XCTAssertTrue(app.staticTexts["Bugünkü plan"].waitForExistence(timeout: 10) || app.staticTexts["BUGÜNKÜ PLAN"].exists)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Sınava'")).firstMatch.exists)
        shot("04-bugun")

        // Paragraf (FR-04).
        tap(app.buttons.containing(NSPredicate(format: "label CONTAINS '1 paragraf oku'")).firstMatch, "Paragraf satırı")
        XCTAssertTrue(app.staticTexts["HEALTH SCIENCES · READING 01"].waitForExistence(timeout: 10))
        shot("05-paragraf")

        // Hedef dışı kelimeye dokununca kişisel listeye ekleme penceresi (ilk kelime: "There").
        let sentence = app.descendants(matching: .any)["sentence-0"]
        if sentence.waitForExistence(timeout: 3) {
            sentence.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.15)).tap()
            XCTAssertTrue(app.buttons["add-personal-word"].waitForExistence(timeout: 5), "Paragraftan kelime ekleme penceresi")
            shot("05b-kelime-ekle")
            tap(app.buttons["Kapat"], "Ekleme penceresini kapat")
            let closed = NSPredicate(format: "exists == false")
            expectation(for: closed, evaluatedWith: app.buttons["add-personal-word"])
            waitForExpectations(timeout: 5)
        }
        let chip = app.buttons["peek-evidence"]
        XCTAssertTrue(chip.waitForExistence(timeout: 5), "Kelime düğmesi")
        for _ in 0..<3 where !chip.isHittable { app.swipeUp() }
        let start = Date()
        tap(chip, "Kelime düğmesi")
        XCTAssertTrue(app.buttons["Kelime kartının tamamı"].waitForExistence(timeout: 5), "Kelime paneli")
        print("Kelime paneli açılma süresi (UI testi, üst sınır): \(Date().timeIntervalSince(start)) s")
        shot("06-kelime-paneli")
        app.buttons["Kelime kartının tamamı"].tap()
        XCTAssertTrue(app.staticTexts["Kalıplar"].waitForExistence(timeout: 5) || app.staticTexts["KALIPLAR"].exists)
        shot("07-kelime-karti")
        app.navigationBars["evidence"].buttons.element(boundBy: 0).tap()
        tap(app.buttons["Kapat"], "Paneli kapat")

        // Anlama soruları (FR-05).
        tap(app.buttons["Anlama sorularına geç"], "Sorulara geç")
        for i in 0..<3 {
            let next = app.buttons[i < 2 ? "Sonraki soru" : "Bitir"]
            tap(app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'A şıkkı'")).firstMatch, until: next, "Soru \(i + 1)")
            if i == 0 { shot("08-anlama-sorusu") }
            if !next.isHittable { app.swipeUp() }
            tap(next, "İlerle \(i + 1)")
        }
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'doğru'")).firstMatch.waitForExistence(timeout: 5))
        tap(app.buttons["Bugün ekranına dön"], "Özet")

        // Paragraf maddesi tamamlandı.
        let navBack = app.navigationBars.buttons.element(boundBy: 0)
        while !app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Sınava'")).firstMatch.exists && navBack.exists {
            navBack.tap()
        }

        // Yeni kelimeler (FR-06, FR-07).
        tap(app.buttons.containing(NSPredicate(format: "label CONTAINS 'yeni kelime'")).firstMatch, "Yeni kelime satırı")
        tap(app.buttons["Öğrendim, tekrara ekle"], "Öğrendim düğmesi")
        shot("09-yeni-kelime")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Alıştırma (FR-08).
        tap(app.buttons.containing(NSPredicate(format: "label CONTAINS 'alıştırma sorusu'")).firstMatch, "Alıştırma satırı")
        XCTAssertTrue(app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'A şıkkı'")).firstMatch.waitForExistence(timeout: 5))
        shot("10-alistirma")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        shot("11-bugun-ilerleme")

        // Ek çalışma: bağlaç boşluğu (FR-21) ve paragraf listesi (FR-34).
        let connector = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Bağlaç boşluğu'")).firstMatch
        for _ in 0..<6 where !(connector.exists && connector.isHittable) { app.swipeUp() }
        XCTAssertTrue(connector.waitForExistence(timeout: 5), "Ek çalışma bölümü")
        tap(connector, "Bağlaç alıştırması")
        tap(app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'A şıkkı'")).firstMatch, "Bağlaç sorusu")
        shot("16-baglac")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let paragraphList = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Bölümdeki bütün okuma parçaları'")).firstMatch
        for _ in 0..<6 where !(paragraphList.exists && paragraphList.isHittable) { app.swipeUp() }
        tap(paragraphList, "Paragraf listesi")
        XCTAssertTrue(app.navigationBars["Paragraflar"].waitForExistence(timeout: 5))
        shot("17-paragraflar")
        let locked = app.buttons.containing(NSPredicate(format: "label CONTAINS 'kilitli'")).firstMatch
        if locked.waitForExistence(timeout: 3) && locked.isHittable {
            locked.tap()
            XCTAssertTrue(app.buttons["Paketleri gör"].waitForExistence(timeout: 5), "Kilitli paragraf önizlemesi")
            shot("18-kilitli-paragraf")
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Deneme sınavı (FR-37).
        let mockRow = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Deneme sınavı'")).firstMatch
        for _ in 0..<6 where !(mockRow.exists && mockRow.isHittable) { app.swipeUp() }
        tap(mockRow, "Deneme sınavı satırı")
        tap(app.buttons.containing(NSPredicate(format: "label CONTAINS 'Deneme 1'")).firstMatch, "Deneme 1")
        shot("23-deneme-bilgi")
        tap(app.buttons["mock-start"], "Denemeye başla")
        tap(app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'B şıkkı'")).firstMatch, "Deneme sorusu 1")
        shot("24-deneme-soru")
        tap(app.buttons["mock-next"], "Sonraki soru")
        tap(app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'C şıkkı'")).firstMatch, "Deneme sorusu 2")
        tap(app.buttons["mock-grid"], "Soru ızgarası")
        shot("25-deneme-izgara")
        tap(app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'Soru 3,'")).firstMatch, "Izgaradan soru 3")
        // Parçalı soru: parça yerinde kalır, büyütülebilir.
        tap(app.buttons["mock-grid"], "Soru ızgarası")
        tap(app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'Soru 21,'")).firstMatch, "Izgaradan soru 21")
        XCTAssertTrue(app.scrollViews["mock-passage"].waitForExistence(timeout: 5), "Parça alanı")
        shot("27-deneme-parca")
        if app.buttons["mock-passage-size"].exists {
            app.buttons["mock-passage-size"].tap()
            shot("28-deneme-parca-buyuk")
            app.buttons["mock-passage-size"].tap()
        }
        tap(app.buttons["mock-next"], "Parçada sonraki soru")
        XCTAssertTrue(app.scrollViews["mock-passage"].exists, "Parça sonraki soruda da görünür")
        tap(app.buttons["mock-finish"], "Bitir")
        tap(app.alerts.buttons["Bitir"], "Bitirme onayı")
        XCTAssertTrue(app.staticTexts["mock-score"].waitForExistence(timeout: 5), "Deneme sonucu")
        shot("26-deneme-sonuc")
        tap(app.buttons["Kapat"], "Denemeyi kapat")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Sekmeler.
        tab("Kelimeler").tap()
        XCTAssertTrue(app.buttons.containing(NSPredicate(format: "label CONTAINS 'significant'")).firstMatch.waitForExistence(timeout: 5))
        shot("12-kelimeler")
        // Yanlışlarım (FR-24): anlama sorularında hep A seçildiği için liste büyük olasılıkla dolu.
        let mistakesSegment = app.buttons["Yanlış"]
        if mistakesSegment.waitForExistence(timeout: 3) {
            mistakesSegment.tap()
            shot("12b-yanlislar")
            let wrongRow = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Senin yanıtın'")).firstMatch
            if wrongRow.waitForExistence(timeout: 3) {
                wrongRow.tap()
                XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'kez yanlış'")).firstMatch.waitForExistence(timeout: 5))
                shot("12c-yanlis-ayrinti")
                app.navigationBars.buttons.element(boundBy: 0).tap()
            }
            app.buttons["Tümü"].tap()
        }
        tab("İlerleme").tap()
        XCTAssertTrue(app.descendants(matching: .any).containing(NSPredicate(format: "label CONTAINS 'Öğrenilen kelime'")).firstMatch.waitForExistence(timeout: 5))
        shot("13-ilerleme")
        let mockResult = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Deneme 1' AND label CONTAINS 'puan'")).firstMatch
        for _ in 0..<3 where !(mockResult.exists && mockResult.isHittable) { app.swipeUp() }
        tap(mockResult, "İlerleme'de deneme sonucu")
        XCTAssertTrue(app.staticTexts["mock-score"].waitForExistence(timeout: 5), "İlerleme'den sonuç ayrıntısı")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        tab("Ayarlar").tap()
        XCTAssertTrue(app.buttons["Satın alımları geri yükle"].waitForExistence(timeout: 5))
        shot("14-ayarlar")
        app.buttons["Paketleri gör"].tap()
        XCTAssertTrue(app.staticTexts["Bütün kelimeler ve paragraflar"].waitForExistence(timeout: 5))
        shot("15-paketler")
    }

    /// Yeni cihazın daha yeni tarihli boş ayar kaydı, eski cihazın ayarlarını ve serisini silmemeli (FR-17).
    /// Ücretsiz kelimeler bittiğinde Bugün ekranı paketlere yönlendirir (FR-18).
    func testSyncedSettingsSurviveAndPaywallPointer() throws {
        app.terminate()
        app.launchArguments.append("-syncDemo")
        app.launch()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Sınava'")).firstMatch.waitForExistence(timeout: 15),
                      "İlk kurulum yeniden açılmamalı")
        XCTAssertTrue(app.descendants(matching: .any).containing(NSPredicate(format: "label == 'Seri 12 gün'")).firstMatch.exists, "Seri korunmalı")
        shot("29-kelimeler-bitti")
        // Yeni cihazdaki seviye testi, eski cihazda öğrenilen 100 kelimeyi "tanıdık"a düşürmemeli.
        tab("İlerleme").tap()
        XCTAssertTrue(app.descendants(matching: .any).containing(
            NSPredicate(format: "label CONTAINS 'Öğrenilen kelime' AND label CONTAINS '100'")).firstMatch.waitForExistence(timeout: 5),
            "Kelime ilerlemesi korunmalı")
        shot("30-ilerleme-korundu")
        tab("Bugün").tap()
        tap(app.buttons["today-paywall"], "Paketlere yönlendirme")
        XCTAssertTrue(app.staticTexts["Bütün kelimeler ve paragraflar"].waitForExistence(timeout: 5))
    }

    func testLevelTestAndDeepLinks() throws {
        let yds = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Genel YDS'")).firstMatch
        tap(app.buttons["Başla"], until: yds, "Karşılama ekranı")
        tap(yds, "Bölüm")
        tap(app.buttons.containing(NSPredicate(format: "label CONTAINS 'YDS/1 2027'")).firstMatch, "Sınav")
        tap(app.buttons["Teste başla"], "Seviye testi")
        XCTAssertTrue(app.staticTexts["Soru 1 / 20"].waitForExistence(timeout: 5))
        shot("20-seviye-testi")
        for _ in 0..<20 {
            tap(app.buttons["Bilmiyorum"], "Bilmiyorum")
        }
        XCTAssertTrue(app.staticTexts["Başlangıç"].waitForExistence(timeout: 5))
        shot("21-seviye-sonucu")
        tap(app.buttons["Devam"], "Devam")
        XCTAssertTrue(tab("Bugün").waitForExistence(timeout: 5))
        shot("22-bugun-yds")
    }
}

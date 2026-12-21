import XCTest

/// App Store ekran görüntüleri. Normal CI'da atlanır; `[screenshots]` iş akışında çalışır.
final class StoreScreenshotTests: XCTestCase {
    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(demo: Bool) {
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"]
        if demo { app.launchArguments.append("-storeDemo") }
        app.launch()
    }

    private func shot(_ name: String) {
        sleep(1)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "store-" + name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tap(_ element: XCUIElement, _ message: String) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), message)
        element.tap()
    }

    private func containing(_ text: String) -> XCUIElement {
        app.buttons.containing(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func backToToday() {
        let navBack = app.navigationBars.buttons.element(boundBy: 0)
        for _ in 0..<4 where !app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Sınava'")).firstMatch.exists {
            guard navBack.exists else { break }
            navBack.tap()
        }
    }

    func testSectionPicker() throws {
        launch(demo: false)
        let health = containing("YÖKDİL Sağlık")
        for _ in 0..<3 where !health.exists {
            app.buttons["Başla"].tap()
            _ = health.waitForExistence(timeout: 5)
        }
        XCTAssertTrue(health.exists)
        shot("2-bolum")
    }

    func testDemoScreens() throws {
        launch(demo: true)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Sınava'")).firstMatch.waitForExistence(timeout: 15))
        shot("3-bugun")

        // Okuma, kelime paneli açık.
        tap(containing("1 paragraf oku"), "Paragraf satırı")
        let chip = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'peek-'")).firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "Hedef kelime")
        for _ in 0..<3 where !chip.isHittable { app.swipeUp() }
        chip.tap()
        XCTAssertTrue(app.buttons["Kelime kartının tamamı"].waitForExistence(timeout: 5), "Kelime paneli")
        shot("1-okuma")
        tap(app.buttons["Kapat"], "Paneli kapat")
        backToToday()

        // Tekrar kartı.
        let review = app.buttons.containing(NSPredicate(format: "label CONTAINS ' tekrar'")).firstMatch
        for _ in 0..<3 where !(review.exists && review.isHittable) { app.swipeUp() }
        tap(review, "Tekrar satırı")
        tap(app.buttons["Anlamı göster"], "Anlamı göster")
        shot("4-tekrar")
        backToToday()

        // Deneme sonucu.
        let mockRow = containing("Deneme sınavı")
        for _ in 0..<6 where !(mockRow.exists && mockRow.isHittable) { app.swipeUp() }
        tap(mockRow, "Deneme sınavı")
        tap(containing("Deneme 1"), "Deneme 1")
        let result = app.buttons.containing(NSPredicate(format: "label CONTAINS 'puan'")).firstMatch
        for _ in 0..<3 where !(result.exists && result.isHittable) { app.swipeUp() }
        tap(result, "Sonuç satırı")
        XCTAssertTrue(app.staticTexts["mock-score"].waitForExistence(timeout: 5))
        shot("5-deneme")
    }
}

import XCTest
@testable import VocabCore

final class AccessAndSyncTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func testQuarterlyExpiresAfterNinetyDays() { // T-18
        let records = [PurchaseRecord(productID: StoreProductID.quarterly, purchaseDate: t0)]
        XCTAssertTrue(AccessPolicy.hasPremium(records, now: t0.addingTimeInterval(89 * 86_400)))
        XCTAssertFalse(AccessPolicy.hasPremium(records, now: t0.addingTimeInterval(90 * 86_400 + 1)))
    }

    func testLifetimeAndRevocation() {
        XCTAssertTrue(AccessPolicy.hasPremium([PurchaseRecord(productID: StoreProductID.lifetime, purchaseDate: t0)], now: .distantFuture))
        XCTAssertFalse(AccessPolicy.hasPremium([PurchaseRecord(productID: StoreProductID.lifetime, purchaseDate: t0, revoked: true)], now: t0))
        XCTAssertFalse(AccessPolicy.hasPremium([], now: t0))
    }

    func testFreeTier() {
        let words = Fixtures.section(count: 300)
        let free = AccessPolicy.freeWordIDs(in: words.shuffled())
        XCTAssertEqual(free.count, 100)
        XCTAssertTrue(free.contains("w0000"))
        XCTAssertFalse(free.contains("w0100"))
        let paras = (1...10).map { Paragraph(id: "p\($0)", section: .health, order: $0, title: "", sentences: [], targets: [], questionIDs: []) }
        XCTAssertEqual(AccessPolicy.freeParagraphIDs(in: paras), ["p1", "p2", "p3", "p4", "p5"])
    }

    func testLastWriterWins() { // T-16
        struct Rec { var key: String; var updated: Date; var grade: String }
        let items = [
            Rec(key: "w1", updated: t0, grade: "iphone"),
            Rec(key: "w1", updated: t0.addingTimeInterval(60), grade: "ipad"),
            Rec(key: "w2", updated: t0, grade: "only"),
        ]
        let r = SyncMerge.resolve(items, key: \.key, updatedAt: \.updated)
        XCTAssertEqual(r.keep.count, 2)
        XCTAssertEqual(r.keep.first { $0.key == "w1" }?.grade, "ipad")
        XCTAssertEqual(r.discard.map(\.grade), ["iphone"])
    }

    private func settings(_ section: String, done: Bool = true, streak: Int = 0, last: String? = nil,
                          at offset: TimeInterval) -> SettingsSnapshot {
        var s = SettingsSnapshot(updatedAt: t0.addingTimeInterval(offset))
        s.activeSection = section
        s.onboardingDone = done
        s.streak = StreakState(count: streak, lastCompletedDay: last.map(Fixtures.day))
        return s
    }

    func testNewDeviceDoesNotEraseSettings() throws { // T-16
        let iphone = settings("saglik", streak: 12, last: "2027-01-10", at: 0)
        let ipad = settings("", done: false, at: 86_400)  // yeni kurulum, daha yeni tarihli boş kayıt
        for items in [[iphone, ipad], [ipad, iphone]] {
            let merged = try XCTUnwrap(SyncMerge.mergeSettings(items))
            XCTAssertEqual(merged.value, iphone)
            XCTAssertEqual(items[merged.keep], iphone)
        }
        XCTAssertNil(SyncMerge.mergeSettings([]))
    }

    func testBothDevicesOnboardedKeepNewestChoiceAndStreak() throws { // T-16
        let iphone = settings("saglik", streak: 12, last: "2027-01-10", at: 0)
        var ipad = settings("fen", at: 60)
        ipad.reminderHour = 9
        for items in [[iphone, ipad], [ipad, iphone]] {
            let merged = try XCTUnwrap(SyncMerge.mergeSettings(items))
            XCTAssertEqual(items[merged.keep], ipad)
            XCTAssertEqual(merged.value.activeSection, "fen")
            XCTAssertEqual(merged.value.reminderHour, 9)
            XCTAssertEqual(merged.value.streak, iphone.streak)
            XCTAssertEqual(merged.value.updatedAt, ipad.updatedAt)
            // Birleşmiş değer yeniden birleşince değişmez (cihazlar arasında gidip gelme olmaz).
            XCTAssertEqual(SyncMerge.mergeSettings([merged.value, iphone])?.value, merged.value)
        }
    }

    func testSameDateSettingsMergeIsOrderIndependent() throws {
        let a = settings("saglik", at: 0), b = settings("yds", at: 0)
        let ab = try XCTUnwrap(SyncMerge.mergeSettings([a, b])), ba = try XCTUnwrap(SyncMerge.mergeSettings([b, a]))
        XCTAssertEqual(ab.value, ba.value)
        XCTAssertEqual([a, b][ab.keep], [b, a][ba.keep])
    }

    func testLevelTestOnNewDeviceKeepsStudiedProgress() throws { // T-16
        let today = Fixtures.day("2027-01-10")
        let later = t0.addingTimeInterval(86_400)
        let learned = ProgressSnapshot(srs: SRSState(status: .learned, stage: 4, nextReview: today, wrongCount: 1), updatedAt: t0)
        let introduced = SpacedRepetition.introduce(.new, today: today)
        let fromNewDevice: [ProgressSnapshot] = [
            ProgressSnapshot(srs: .new, isFavorite: true, updatedAt: later),
            ProgressSnapshot(srs: SpacedRepetition.markFamiliar(.new, today: today), updatedAt: later),
            ProgressSnapshot(srs: introduced, updatedAt: later),
        ]
        for new in fromNewDevice {
            for items in [[learned, new], [new, learned]] {
                let merged = try XCTUnwrap(SyncMerge.mergeProgress(items))
                XCTAssertEqual(items[merged.keep], learned)
                XCTAssertEqual(merged.value.srs, learned.srs)
                XCTAssertEqual(merged.value.isFavorite, new.isFavorite, "favori kaybolmamalı")
                XCTAssertEqual(merged.value.updatedAt, learned.updatedAt)
            }
        }
        // Yeni öğrenilen kelime, daha yeni tarihli seviye testi kaydına üstün gelir.
        let started = ProgressSnapshot(srs: introduced, updatedAt: t0)
        XCTAssertEqual(SyncMerge.mergeProgress([fromNewDevice[1], started])?.value, started)
        XCTAssertNil(SyncMerge.mergeProgress([]))
    }

    func testReviewedOnBothDevicesNewestWins() throws { // T-16
        let today = Fixtures.day("2027-01-10")
        let old = ProgressSnapshot(srs: SRSState(status: .learned, stage: 4, nextReview: today), updatedAt: t0)
        // Yeni cihazda "Bilmiyorum" denmiş: daha yeni ve gerçek bir değerlendirme.
        let new = ProgressSnapshot(srs: SpacedRepetition.review(.new, grade: .again, today: today).state,
                                   updatedAt: t0.addingTimeInterval(60))
        for items in [[old, new], [new, old]] {
            XCTAssertEqual(SyncMerge.mergeProgress(items)?.value, new)
        }
        // Sonradan zor işaretlenen kelime, eski çalışılmış kayıt kalsa da zor listesinde kalır.
        let hard = ProgressSnapshot(srs: SRSState(isHard: true), updatedAt: t0.addingTimeInterval(60))
        let merged = try XCTUnwrap(SyncMerge.mergeProgress([old, hard]))
        XCTAssertEqual(merged.value.srs.stage, 4)
        XCTAssertTrue(merged.value.srs.isHard)
    }

    func testStreakMerge() {
        func s(_ count: Int, _ last: String?) -> StreakState { StreakState(count: count, lastCompletedDay: last.map(Fixtures.day)) }
        XCTAssertEqual(SyncMerge.mergeStreaks([]), s(0, nil))
        XCTAssertEqual(SyncMerge.mergeStreaks([s(0, nil), s(3, "2027-01-05")]), s(3, "2027-01-05"))
        // Bitişik: dün biten 10 + bugün başlayan 1.
        XCTAssertEqual(SyncMerge.mergeStreaks([s(1, "2027-01-11"), s(10, "2027-01-10")]), s(11, "2027-01-11"))
        // Örtüşen.
        XCTAssertEqual(SyncMerge.mergeStreaks([s(3, "2027-01-11"), s(5, "2027-01-10")]), s(6, "2027-01-11"))
        // Aralarında boş gün varsa yalnızca son seri.
        XCTAssertEqual(SyncMerge.mergeStreaks([s(2, "2027-01-11"), s(9, "2027-01-08")]), s(2, "2027-01-11"))
        // Aynı gün: büyük olan.
        XCTAssertEqual(SyncMerge.mergeStreaks([s(0, "2027-01-11"), s(4, "2027-01-11")]), s(4, "2027-01-11"))
        // Sıfırlanmış kayıt eski seriyi canlandırmaz.
        XCTAssertEqual(SyncMerge.mergeStreaks([s(0, "2027-01-11"), s(4, "2027-01-05")]), s(0, "2027-01-11"))
    }

    func testErrorReportContainsIDs() { // FR-19
        let url = ErrorReport.mailtoURL(kind: .word, contentID: "sag-0001", appVersion: "1.0 (3)", contentVersion: "saglik:x", system: "iOS 18.2")
        let s = url!.absoluteString.removingPercentEncoding!
        XCTAssertTrue(s.hasPrefix("mailto:"))
        XCTAssertTrue(s.contains("sag-0001"))
        XCTAssertTrue(s.contains("1.0 (3)"))
        XCTAssertTrue(s.contains("saglik:x"))
    }

    func testDeepLinks() {
        XCTAssertEqual(DeepLink(url: DeepLink.word("sag-0001").url), .word("sag-0001"))
        XCTAssertEqual(DeepLink(url: DeepLink.review.url), .review)
        XCTAssertNil(DeepLink(url: URL(string: "https://example.com")!))
    }

    func testWidgetSnapshotStaleCompletion() { // T-19
        var s = WidgetSnapshot.placeholder
        s.day = Fixtures.day("2027-01-10")
        s.completion = 1
        XCTAssertEqual(s.completion(on: Fixtures.day("2027-01-10")), 1)
        XCTAssertEqual(s.completion(on: Fixtures.day("2027-01-11")), 0)
    }
}

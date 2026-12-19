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

import Foundation

/// Uygulamanın widget için App Group'a yazdığı özet (FR-14).
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public struct WordOfDay: Codable, Equatable, Sendable {
        public var id: String
        public var word: String
        public var meaning: String
        public var pattern: String?
        public var patternTr: String?

        public init(id: String, word: String, meaning: String, pattern: String?, patternTr: String?) {
            self.id = id
            self.word = word
            self.meaning = meaning
            self.pattern = pattern
            self.patternTr = patternTr
        }
    }

    public var day: Day
    public var examName: String
    public var examDate: Day
    public var completion: Double
    public var pendingReviews: Int
    public var wordOfDay: WordOfDay?

    public init(day: Day, examName: String, examDate: Day, completion: Double, pendingReviews: Int, wordOfDay: WordOfDay?) {
        self.day = day
        self.examName = examName
        self.examDate = examDate
        self.completion = completion
        self.pendingReviews = pendingReviews
        self.wordOfDay = wordOfDay
    }

    public static let appGroup = "group.com.hkahveci.akademikkelime"
    public static let storageKey = "widgetSnapshot"

    /// Widget gece yarısından sonra eski özeti gösterirse tamamlanma sıfır sayılır.
    public func completion(on today: Day) -> Double { today == day ? completion : 0 }

    public func daysLeft(on today: Day) -> Int { today.days(until: examDate) }

    public static let placeholder = WidgetSnapshot(
        day: Day.today(), examName: "YÖKDİL/1 2027", examDate: Day(year: 2027, month: 2, day: 28),
        completion: 0.6, pendingReviews: 12,
        wordOfDay: WordOfDay(id: "saglik-0008", word: "significant", meaning: "önemli, anlamlı",
                             pattern: "a significant difference", patternTr: "anlamlı bir fark"))

    /// Günün kelimesi: bugünün yeni kelimelerinden, tarihe göre sabit seçim.
    public static func pickWordOfDay(from ids: [String], day: Day) -> String? {
        guard !ids.isEmpty else { return nil }
        let index = abs(day.year * 400 + day.month * 31 + day.day) % ids.count
        return ids[index]
    }
}

/// Uygulamanın derin bağlantıları (widget dokunuşları için).
public enum DeepLink: Equatable, Sendable {
    case today
    case review
    case word(String)

    public static let scheme = "akademikkelime"

    public var url: URL {
        switch self {
        case .today: return URL(string: "\(DeepLink.scheme)://today")!
        case .review: return URL(string: "\(DeepLink.scheme)://review")!
        case .word(let id): return URL(string: "\(DeepLink.scheme)://word/\(id)")!
        }
    }

    public init?(url: URL) {
        guard url.scheme == DeepLink.scheme else { return nil }
        switch url.host {
        case "today": self = .today
        case "review": self = .review
        case "word":
            let id = url.pathComponents.filter { $0 != "/" }.first ?? ""
            guard !id.isEmpty else { return nil }
            self = .word(id)
        default: return nil
        }
    }
}

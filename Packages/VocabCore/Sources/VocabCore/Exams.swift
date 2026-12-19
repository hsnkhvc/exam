import Foundation

public struct ExamOption: Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var date: Day

    public init(id: String, name: String, date: Day) {
        self.id = id
        self.name = name
        self.date = date
    }
}

/// Hazır gelen 2027 sınav tarihleri (FR-01). Kullanıcı özel tarih de girebilir.
/// Yeni dönem tarihleri ÖSYM takvimi açıklanınca buraya eklenir.
public enum ExamCalendar {
    public static let presets: [ExamOption] = [
        ExamOption(id: "yokdil-2027-1", name: "YÖKDİL/1 2027", date: Day(year: 2027, month: 2, day: 28)),
        ExamOption(id: "yds-2027-1", name: "YDS/1 2027", date: Day(year: 2027, month: 3, day: 28)),
    ]

    public static let customID = "ozel"

    /// Bölüme göre önerilen sınav.
    public static func suggested(for section: ExamSection) -> ExamOption {
        section == .yds ? presets[1] : presets[0]
    }

    /// Bugünden sonraki hazır sınavlar.
    public static func upcoming(after today: Day) -> [ExamOption] {
        presets.filter { $0.date > today }
    }
}

/// Sınav geri sayımı (FR-13).
public struct Countdown: Equatable, Sendable {
    public var daysLeft: Int
    public var isPast: Bool { daysLeft < 0 }
    public var isToday: Bool { daysLeft == 0 }

    public init(today: Day, exam: Day) { daysLeft = today.days(until: exam) }

    public var text: String {
        if isPast { return "Sınav tarihi geçti" }
        if isToday { return "Sınav bugün" }
        return "Sınava \(daysLeft) gün"
    }
}

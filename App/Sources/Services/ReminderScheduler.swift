import Foundation
import UserNotifications

/// Hatırlatma bildirimi (FR-15). Her gün için ayrı bildirim kurulur; o günün planı tamamlanınca
/// o günün bildirimi kaldırılır (T-19).
enum ReminderScheduler {
    static let daysAhead = 14
    static let prefix = "hatirlatma-"

    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func reschedule(enabled: Bool, hour: Int, minute: Int, todayComplete: Bool, sectionTitle: String) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: pending)
        guard enabled else { return }
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        let calendar = Calendar.current
        let now = Date()
        for offset in 0..<daysAhead {
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)),
                  let fire = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day),
                  fire > now else { continue }
            if offset == 0 && todayComplete { continue }
            let content = UNMutableNotificationContent()
            content.title = "Bugünkü çalışman seni bekliyor"
            content.body = "\(sectionTitle): paragrafını oku, kelimelerini tekrar et."
            content.sound = .default
            let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let request = UNNotificationRequest(identifier: prefix + identifier(for: day, calendar: calendar),
                                                content: content,
                                                trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
            try? await center.add(request)
        }
    }

    /// Plan bugün tamamlandığında bugünün hatırlatmasını kaldırır.
    static func cancelToday() {
        let id = prefix + identifier(for: Date(), calendar: .current)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }

    private static func identifier(for date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

import Foundation

/// "Hata bildir" e-posta taslağı (FR-19).
public enum ErrorReport {
    public static let recipient = "destek@example.com"

    public enum Kind: String, Sendable {
        case word = "Kelime"
        case paragraph = "Paragraf"
        case question = "Soru"
    }

    public static func subject(kind: Kind, contentID: String) -> String {
        "Hata bildirimi: \(kind.rawValue) \(contentID)"
    }

    public static func body(kind: Kind, contentID: String, appVersion: String, contentVersion: String, system: String) -> String {
        """
        Hatayı kısaca anlatın:


        ---
        İçerik türü: \(kind.rawValue)
        İçerik kimliği: \(contentID)
        Uygulama sürümü: \(appVersion)
        İçerik sürümü: \(contentVersion)
        Sistem: \(system)
        """
    }

    public static func mailtoURL(kind: Kind, contentID: String, appVersion: String, contentVersion: String, system: String) -> URL? {
        var c = URLComponents()
        c.scheme = "mailto"
        c.path = recipient
        c.queryItems = [
            URLQueryItem(name: "subject", value: subject(kind: kind, contentID: contentID)),
            URLQueryItem(name: "body", value: body(kind: kind, contentID: contentID, appVersion: appVersion,
                                                   contentVersion: contentVersion, system: system)),
        ]
        return c.url
    }
}

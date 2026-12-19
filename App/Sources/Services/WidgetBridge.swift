import Foundation
import VocabCore
import WidgetKit

/// Widget'ın okuduğu özeti App Group'a yazar (FR-14).
enum WidgetBridge {
    static func write(_ snapshot: WidgetSnapshot) {
        guard let defaults = UserDefaults(suiteName: WidgetSnapshot.appGroup),
              let data = try? JSONEncoder().encode(snapshot) else { return }
        if defaults.data(forKey: WidgetSnapshot.storageKey) == data { return }
        defaults.set(data, forKey: WidgetSnapshot.storageKey)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

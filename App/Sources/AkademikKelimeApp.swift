import SwiftData
import SwiftUI
import VocabCore

@main
struct AkademikKelimeApp: App {
    @State private var model: AppModel

    init() {
        // UI testleri temiz bir durumla başlar: bellek içi depo, sıfırlanmış ayarlar.
        let uiTesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")
        if uiTesting, let bundleID = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: bundleID)
            UserDefaults.standard.set(true, forKey: "iCloudNoticeShown")
        }
        let (container, cloud) = Persistence.makeContainer(inMemory: uiTesting)
        var library = ContentLibrary(sections: [])
        var contentError: String?
        if let url = Bundle.main.url(forResource: "Content", withExtension: nil) {
            do {
                library = try ContentLibrary.load(from: url)
            } catch {
                contentError = String(describing: error)
            }
        } else {
            contentError = "İçerik klasörü uygulama paketinde bulunamadı."
        }
        _model = State(initialValue: AppModel(container: container, cloudEnabled: cloud, content: library,
                                              contentError: contentError))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .modelContainer(model.container)
        }
    }
}

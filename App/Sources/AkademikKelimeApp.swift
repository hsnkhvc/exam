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
        var mockExams: [MockExam] = []
        var contentError: String?
        if let url = Bundle.main.url(forResource: "Content", withExtension: nil) {
            do {
                library = try ContentLibrary.load(from: url)
                mockExams = try MockExamLoader.load(from: url)
            } catch {
                contentError = String(describing: error)
            }
        } else {
            contentError = "İçerik klasörü uygulama paketinde bulunamadı."
        }
        if uiTesting && SyncDemo.isActive { SyncDemo.seed(container.mainContext, content: library) }
        let model = AppModel(container: container, cloudEnabled: cloud, content: library,
                             contentError: contentError, mockExams: mockExams)
        if uiTesting && AppModel.isStoreDemo { model.seedStoreDemo() }
        _model = State(initialValue: model)
    }

    var body: some Scene {
        WindowGroup {
            #if CLOUDKIT_SCHEMA_INIT
            RootView()
                .environment(model)
                .modelContainer(model.container)
                .modifier(CloudKitSchemaInitModifier())
            #else
            RootView()
                .environment(model)
                .modelContainer(model.container)
            #endif
        }
    }
}

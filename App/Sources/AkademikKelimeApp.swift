import SwiftData
import SwiftUI
import VocabCore

@main
struct AkademikKelimeApp: App {
    @State private var model: AppModel

    init() {
        let (container, cloud) = Persistence.makeContainer()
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

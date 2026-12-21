#if CLOUDKIT_SCHEMA_INIT
import CoreData
import SwiftData
import SwiftUI

/// Yalnızca `[icloud-dev]` ile gönderilen tek seferlik TestFlight yapısında derlenir.
/// O yapı iCloud'un Development ortamına bağlanır ve bütün kayıt türlerini oluşturur;
/// ardından CloudKit Console'dan "Deploy Schema Changes" ile Production'a gönderilir.
enum CloudKitSchemaInit {
    static func run() async -> String {
        guard FileManager.default.ubiquityIdentityToken != nil else {
            return "iCloud hesabı kapalı. Ayarlar'dan iCloud'a girip uygulamayı yeniden açın."
        }
        return await Task.detached(priority: .userInitiated) { () -> String in
            do {
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("schema-init.sqlite")
                let description = NSPersistentStoreDescription(url: url)
                description.cloudKitContainerOptions = NSPersistentCloudKitContainerOptions(
                    containerIdentifier: Persistence.cloudContainerID)
                description.shouldAddStoreAsynchronously = false
                guard let model = NSManagedObjectModel.makeManagedObjectModel(for: [
                    WordProgress.self, PersonalWord.self, ParagraphProgress.self, UserSettings.self,
                    SectionSettings.self, MistakeRecord.self, MockAttempt.self,
                ]) else { return "Model oluşturulamadı." }
                let container = NSPersistentCloudKitContainer(name: "SchemaInit", managedObjectModel: model)
                container.persistentStoreDescriptions = [description]
                var loadError: Error?
                container.loadPersistentStores { _, error in loadError = error }
                if let loadError { return "Depo açılamadı: \(loadError.localizedDescription)" }
                try container.initializeCloudKitSchema()
                if let store = container.persistentStoreCoordinator.persistentStores.first {
                    try container.persistentStoreCoordinator.remove(store)
                }
                return "Tamam: iCloud şeması Development ortamında oluşturuldu. Şimdi CloudKit Console'dan Deploy Schema Changes yapabilirsiniz."
            } catch {
                let ns = error as NSError
                return "Hata: \(ns.localizedDescription) [\(ns.domain) \(ns.code)] \(ns.userInfo)"
            }
        }.value
    }
}

struct CloudKitSchemaInitModifier: ViewModifier {
    @State private var message: String?
    @State private var showAlert = false

    func body(content: Content) -> some View {
        content
            .task {
                guard message == nil else { return }
                message = await CloudKitSchemaInit.run()
                showAlert = true
            }
            .alert("iCloud şeması", isPresented: $showAlert) {
                Button("Tamam") {}
            } message: {
                Text(message ?? "")
            }
    }
}
#endif

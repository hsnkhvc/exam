import Foundation
import SwiftData
import VocabCore

enum Persistence {
    static let cloudContainerID = "iCloud.com.hkahveci.akademikkelime"

    static let schema = Schema([
        WordProgress.self, PersonalWord.self, ParagraphProgress.self, UserSettings.self, SectionSettings.self,
        MistakeRecord.self,
        MockAttempt.self,
    ])

    /// iCloud hesabı varsa CloudKit özel veritabanıyla, yoksa yalnızca yerel çalışır (FR-17).
    static func makeContainer(inMemory: Bool = false) -> (container: ModelContainer, cloudEnabled: Bool) {
        if inMemory {
            let memory = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            return (try! ModelContainer(for: schema, configurations: memory), false)
        }
        let iCloudAvailable = FileManager.default.ubiquityIdentityToken != nil
        if iCloudAvailable {
            let config = ModelConfiguration(schema: schema, cloudKitDatabase: .private(cloudContainerID))
            if let container = try? ModelContainer(for: schema, configurations: config) {
                return (container, true)
            }
        }
        let local = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        do {
            return (try ModelContainer(for: schema, configurations: local), false)
        } catch {
            // Depo açılamazsa bellekte çalış; kullanıcı en azından uygulamayı kullanabilsin.
            let memory = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            return (try! ModelContainer(for: schema, configurations: memory), false)
        }
    }

    /// Eşitleme sonrası aynı anahtarlı kopyaları ayıklar: son güncellenen kalır (T-16).
    @MainActor
    static func deduplicate(_ context: ModelContext) {
        func run<T: PersistentModel>(_ type: T.Type, key: (T) -> String, updatedAt: (T) -> Date) {
            guard let all = try? context.fetch(FetchDescriptor<T>()) else { return }
            let r = SyncMerge.resolve(all, key: key, updatedAt: updatedAt)
            for item in r.discard { context.delete(item) }
        }
        run(WordProgress.self, key: \.wordID, updatedAt: \.updatedAt)
        run(PersonalWord.self, key: \.uid, updatedAt: \.updatedAt)
        run(ParagraphProgress.self, key: \.paragraphID, updatedAt: \.updatedAt)
        run(UserSettings.self, key: \.key, updatedAt: \.updatedAt)
        run(SectionSettings.self, key: \.section, updatedAt: \.updatedAt)
        run(MistakeRecord.self, key: \.questionID, updatedAt: \.updatedAt)
        run(MockAttempt.self, key: \.uid, updatedAt: \.updatedAt)
        try? context.save()
    }
}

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
        mergeProgress(context)
        run(PersonalWord.self, key: \.uid, updatedAt: \.updatedAt)
        run(ParagraphProgress.self, key: \.paragraphID, updatedAt: \.updatedAt)
        keepLevelResults(context)
        run(SectionSettings.self, key: \.section, updatedAt: \.updatedAt)
        run(MistakeRecord.self, key: \.questionID, updatedAt: \.updatedAt)
        run(MockAttempt.self, key: \.uid, updatedAt: \.updatedAt)
        if context.hasChanges { try? context.save() }
    }

    /// Yeni cihazda çözülen seviye testi, iCloud'dan sonra gelen kelime ilerlemesini ezmesin.
    @MainActor
    private static func mergeProgress(_ context: ModelContext) {
        guard let all = try? context.fetch(FetchDescriptor<WordProgress>()) else { return }
        for (_, group) in Dictionary(grouping: all, by: \.wordID) where group.count > 1 {
            let snapshots = group.map { ProgressSnapshot(srs: $0.srs, isFavorite: $0.isFavorite, updatedAt: $0.updatedAt) }
            guard let merged = SyncMerge.mergeProgress(snapshots) else { continue }
            for (i, record) in group.enumerated() where i != merged.keep { context.delete(record) }
            guard merged.value != snapshots[merged.keep] else { continue }
            let record = group[merged.keep]
            record.srs = merged.value.srs
            record.isFavorite = merged.value.isFavorite
            record.updatedAt = merged.value.updatedAt
        }
    }

    /// İkinci cihazda yeniden seçilen sınav, ilk cihazdaki seviye testi sonucunu silmesin.
    @MainActor
    private static func keepLevelResults(_ context: ModelContext) {
        guard let all = try? context.fetch(FetchDescriptor<SectionSettings>()) else { return }
        for (_, group) in Dictionary(grouping: all, by: \.section) where group.count > 1 {
            let sorted = group.sorted { $0.updatedAt > $1.updatedAt }
            guard !sorted[0].levelTestDone, let tested = sorted.first(where: \.levelTestDone) else { continue }
            sorted[0].level = tested.level
            sorted[0].levelTestDone = true
        }
    }

    /// Ayar kayıtlarını tek kayda indirir ve birleşmiş değeri döndürür; hiç kayıt yoksa nil.
    @MainActor
    static func mergeSettings(_ context: ModelContext) -> SettingsSnapshot? {
        guard let all = try? context.fetch(FetchDescriptor<UserSettings>()),
              let merged = SyncMerge.mergeSettings(all.map(\.snapshot)) else { return nil }
        for (i, record) in all.enumerated() where i != merged.keep { context.delete(record) }
        if all[merged.keep].snapshot != merged.value { all[merged.keep].snapshot = merged.value }
        if context.hasChanges { try? context.save() }
        return merged.value
    }
}

import Foundation
import SwiftData
import VocabCore

// CloudKit ile eşitlenen modellerde bütün özelliklerin varsayılan değeri olmalı, benzersizlik
// kısıtı kullanılamaz. Aynı anahtarlı kopyalar Persistence.deduplicate ile ayıklanır (FR-17).

/// Kelime ilerlemesi (veri modeli: kelime id, durum, aralık basamağı, sonraki tekrar, yanlış sayısı,
/// favori, zor, son güncelleme). Kişisel kelimeler "p-<uid>" kimliğiyle burada izlenir.
@Model
final class WordProgress {
    var wordID: String = ""
    var section: String = ""
    var status: String = WordStatus.new.rawValue
    var stage: Int = 0
    var nextReview: String? = nil
    var wrongCount: Int = 0
    var isFavorite: Bool = false
    var isHard: Bool = false
    var updatedAt: Date = Date()

    init(wordID: String, section: String) {
        self.wordID = wordID
        self.section = section
        self.updatedAt = Date()
    }

    var srs: SRSState {
        get {
            SRSState(status: WordStatus(rawValue: status) ?? .new, stage: stage,
                     nextReview: nextReview.flatMap(Day.init(iso:)), wrongCount: wrongCount, isHard: isHard)
        }
        set {
            status = newValue.status.rawValue
            stage = newValue.stage
            nextReview = newValue.nextReview?.iso
            wrongCount = newValue.wrongCount
            isHard = newValue.isHard
            updatedAt = Date()
        }
    }

    var isPersonal: Bool { wordID.hasPrefix("p-") }
}

/// Fotoğraftan ya da paragraftan eklenen kişisel kelime (FR-11). Fotoğraf saklanmaz.
@Model
final class PersonalWord {
    var uid: String = UUID().uuidString
    var text: String = ""
    var lemma: String = ""
    var meaning: String = ""
    var source: String = "fotograf"   // "fotograf" ya da "paragraf"
    var section: String = ""
    /// Paragraftan eklendiyse kelimenin geçtiği cümle ve Türkçesi; tekrar kartında örnek olarak gösterilir.
    var context: String = ""
    var contextTranslation: String = ""
    var addedAt: Date = Date()
    var updatedAt: Date = Date()

    init(text: String, lemma: String, meaning: String, section: String) {
        self.uid = UUID().uuidString
        self.text = text
        self.lemma = lemma
        self.meaning = meaning
        self.section = section
        self.addedAt = Date()
        self.updatedAt = Date()
    }

    var progressID: String { "p-\(uid)" }
}

/// Yanlış yanıtlanan soru (FR-24). Anlama sorusunda yalnızca kimlik; alıştırma sorularında
/// soru kendisi JSON olarak saklanır, çünkü bu sorular içerikten her gün yeniden üretilir.
/// Üst üste iki doğru yanıtta kayıt silinir.
@Model
final class MistakeRecord {
    var questionID: String = ""
    var section: String = ""
    var kind: String = ""
    var payload: String = ""
    var wrongCount: Int = 0
    var correctStreak: Int = 0
    /// Son yanlış yanıtta seçilen şık (-1: bilinmiyor).
    var lastWrongChoice: Int = -1
    var lastAnswered: Date = Date()
    var updatedAt: Date = Date()

    init(questionID: String, section: String, kind: String, payload: String) {
        self.questionID = questionID
        self.section = section
        self.kind = kind
        self.payload = payload
        self.lastAnswered = Date()
        self.updatedAt = Date()
    }
}

/// Deneme sınavı çözümü (FR-37). Yanıtlar "soruKimliği:şık" çiftleri olarak saklanır.
@Model
final class MockAttempt {
    var uid: String = UUID().uuidString
    var examID: String = ""
    var section: String = ""
    var answersText: String = ""
    var flaggedText: String = ""
    var currentIndex: Int = 0
    var elapsedSeconds: Int = 0
    var startedAt: Date = Date()
    var finishedAt: Date?
    var correctCount: Int = 0
    var updatedAt: Date = Date()

    init(examID: String, section: String) {
        self.uid = UUID().uuidString
        self.examID = examID
        self.section = section
        self.startedAt = Date()
        self.updatedAt = Date()
    }

    var answers: [String: Int] {
        get {
            var map: [String: Int] = [:]
            for pair in answersText.split(separator: ",") {
                let parts = pair.split(separator: ":")
                if parts.count == 2, let v = Int(parts[1]) { map[String(parts[0])] = v }
            }
            return map
        }
        set {
            answersText = newValue.sorted { $0.key < $1.key }.map { "\($0.key):\($0.value)" }.joined(separator: ",")
        }
    }

    var flagged: Set<String> {
        get { Set(flaggedText.split(separator: ",").map(String.init)) }
        set { flaggedText = newValue.sorted().joined(separator: ",") }
    }
}

/// Paragraf ilerlemesi: okundu tarihi, soru yanıtları ve doğru sayısı.
@Model
final class ParagraphProgress {
    var paragraphID: String = ""
    var section: String = ""
    var readOn: String? = nil
    var answersJSON: String = "{}"
    var answeredCount: Int = 0
    var correctCount: Int = 0
    var updatedAt: Date = Date()

    init(paragraphID: String, section: String) {
        self.paragraphID = paragraphID
        self.section = section
        self.updatedAt = Date()
    }

    var answers: [String: Int] {
        get { (try? JSONDecoder().decode([String: Int].self, from: Data(answersJSON.utf8))) ?? [:] }
        set { answersJSON = (try? String(data: JSONEncoder().encode(newValue), encoding: .utf8) ?? "{}") ?? "{}" }
    }
}

/// Kullanıcı ayarları (tek kayıt, anahtar "main").
@Model
final class UserSettings {
    var key: String = "main"
    var activeSection: String = ""
    var onboardingDone: Bool = false
    var reminderEnabled: Bool = true
    var reminderHour: Int = 20
    var reminderMinute: Int = 0
    var streak: Int = 0
    var lastCompletedDay: String? = nil
    var updatedAt: Date = Date()

    init() {
        self.updatedAt = Date()
    }

    var snapshot: SettingsSnapshot {
        get {
            var s = SettingsSnapshot(updatedAt: updatedAt)
            s.activeSection = activeSection
            s.onboardingDone = onboardingDone
            s.reminderEnabled = reminderEnabled
            s.reminderHour = reminderHour
            s.reminderMinute = reminderMinute
            s.streak = StreakState(count: streak, lastCompletedDay: lastCompletedDay.flatMap(Day.init(iso:)))
            return s
        }
        set {
            activeSection = newValue.activeSection
            onboardingDone = newValue.onboardingDone
            reminderEnabled = newValue.reminderEnabled
            reminderHour = newValue.reminderHour
            reminderMinute = newValue.reminderMinute
            streak = newValue.streak.count
            lastCompletedDay = newValue.streak.lastCompletedDay?.iso
            updatedAt = newValue.updatedAt
        }
    }
}

/// Bölüme özgü ayarlar: her bölümün sınavı, seviyesi ve ilerlemesi ayrı tutulur (FR-01).
@Model
final class SectionSettings {
    var section: String = ""
    var examID: String = ""
    var examName: String = ""
    var examDate: String = ""
    var level: String? = nil
    var levelTestDone: Bool = false
    var updatedAt: Date = Date()

    init(section: String) {
        self.section = section
        self.updatedAt = Date()
    }

    var examDay: Day? { Day(iso: examDate) }
    var levelValue: Level? { level.flatMap(Level.init(rawValue:)) }
}

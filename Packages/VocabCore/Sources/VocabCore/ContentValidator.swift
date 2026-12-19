import Foundation

/// İçerik kurallarının otomatik denetimi ("İçerik gereksinimleri" bölümü).
/// Hatalar yayını durdurur; uyarılar hedef sayılara ve önerilere ilişkindir.
public enum ContentValidator {
    public struct Issue: CustomStringConvertible, Equatable {
        public enum Severity: String { case error = "HATA", warning = "UYARI" }
        public var severity: Severity
        public var id: String
        public var message: String
        public var description: String { "[\(severity.rawValue)] \(id): \(message)" }
    }

    public static let targetWordCounts: [ExamSection: Int] = [.health: 600, .science: 600, .social: 600, .yds: 1000]
    public static let targetParagraphs = 40
    public static let paragraphWordRange = 80...120
    public static let maxContentBytes = 15 * 1024 * 1024

    public static func validate(_ library: ContentLibrary, requireApproval: Bool = false) -> [Issue] {
        var issues: [Issue] = []
        func error(_ id: String, _ m: String) { issues.append(Issue(severity: .error, id: id, message: m)) }
        func warn(_ id: String, _ m: String) { issues.append(Issue(severity: .warning, id: id, message: m)) }

        var allIDs: Set<String> = []
        func checkUnique(_ id: String) {
            if !allIDs.insert(id).inserted { error(id, "kimlik birden fazla kez kullanılmış") }
        }

        for section in ExamSection.allCases {
            guard let content = library.sections[section] else {
                error(section.rawValue, "bölüm dosyası yok")
                continue
            }
            let words = content.words
            let paragraphs = content.paragraphs
            let questions = Dictionary(content.questions.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            let wordIDs = Set(words.map(\.id))

            // Kelimeler
            var ranks: Set<Int> = []
            for w in words {
                checkUnique(w.id)
                if !ranks.insert(w.rank).inserted { error(w.id, "sıklık sırası (\(w.rank)) tekrarlanmış") }
                if w.meanings.isEmpty || w.meanings.contains(where: { $0.isEmpty }) { error(w.id, "Türkçe anlam eksik") }
                if w.example.en.isEmpty || w.example.tr.isEmpty { error(w.id, "örnek cümle ya da çevirisi eksik") }
                if ExerciseGenerator.occurrence(of: w.word, in: w.example.en) == nil {
                    error(w.id, "örnek cümlede “\(w.word)” geçmiyor")
                }
                if w.patterns.isEmpty || w.patterns.count > 2 { error(w.id, "kelime başına 1–2 kalıp olmalı (\(w.patterns.count))") }
                for p in w.patterns where p.en.isEmpty || p.tr.isEmpty { error(w.id, "kalıp ya da çevirisi eksik") }
                // Bağlam kuralı: paragraf + örnek cümle + kalıplar ≥ 3.
                let contexts = (w.paragraphIDs.isEmpty ? 0 : 1) + 1 + w.patterns.count
                if contexts < 3 { error(w.id, "en az üç bağlamda görünmeli (şu an \(contexts))") }
                for pid in w.paragraphIDs {
                    guard let p = library.paragraphsByID[pid] else { error(w.id, "bilinmeyen paragraf \(pid)"); continue }
                    if !p.targets.contains(where: { $0.wordID == w.id }) {
                        error(w.id, "\(pid) paragrafında hedef kelime olarak işaretli değil")
                    }
                }
                if requireApproval && !w.approved { error(w.id, "kontrolcü onayı yok") }
            }

            // Paragraflar
            var orders: Set<Int> = []
            for p in paragraphs {
                checkUnique(p.id)
                if !orders.insert(p.order).inserted { error(p.id, "sıra numarası (\(p.order)) tekrarlanmış") }
                if !paragraphWordRange.contains(p.wordCount) {
                    error(p.id, "metin \(p.wordCount) kelime; 80–120 olmalı")
                }
                if p.sentences.contains(where: { $0.en.isEmpty || $0.tr.isEmpty }) { error(p.id, "cümle ya da çevirisi eksik") }
                if !(10...15).contains(p.targets.count) { warn(p.id, "hedef kelime sayısı \(p.targets.count); 10–15 önerilir") }
                for t in p.targets {
                    guard wordIDs.contains(t.wordID), let w = library.wordsByID[t.wordID] else {
                        error(p.id, "hedef kelime \(t.wordID) bu bölümde yok"); continue
                    }
                    if !w.paragraphIDs.contains(p.id) { error(p.id, "\(t.wordID) kelimesinin paragraf listesinde yok") }
                    let found = p.sentences.contains { !Highlighter.matches(in: $0.en, targets: [t]).isEmpty }
                    if !found { error(p.id, "“\(t.form)” metinde geçmiyor") }
                }
                let qs = p.questionIDs.compactMap { questions[$0] }
                if qs.count != 3 || p.questionIDs.count != 3 { error(p.id, "3 anlama sorusu olmalı") }
                let kinds = Set(qs.map(\.kind))
                if kinds != [.mainIdea, .inference, .context] { error(p.id, "sorular ana fikir, çıkarım ve bağlam olmalı") }
                for q in qs {
                    if q.paragraphID != p.id { error(q.id, "paragraf bağlantısı \(p.id) olmalı") }
                    if q.kind == .context {
                        guard let wid = q.wordID, p.targets.contains(where: { $0.wordID == wid }) else {
                            error(q.id, "bağlam sorusu paragraftaki bir hedef kelimeye bağlı olmalı"); continue
                        }
                    }
                }
                if requireApproval && !p.approved { error(p.id, "kontrolcü onayı yok") }
            }

            // Sorular
            for q in content.questions {
                checkUnique(q.id)
                if q.options.count != 5 { error(q.id, "5 şık olmalı (\(q.options.count))") }
                if !(0..<q.options.count).contains(q.answerIndex) { error(q.id, "doğru şık aralık dışında") }
                if Set(q.options.map { $0.lowercased() }).count != q.options.count { error(q.id, "şıklar tekrarlanıyor") }
                if q.text.isEmpty { error(q.id, "soru metni boş") }
                if q.kind != .level && q.explanation.isEmpty { error(q.id, "Türkçe açıklama eksik") }
                if q.kind == .level {
                    guard let wid = q.wordID, wordIDs.contains(wid) else { error(q.id, "seviye sorusu bölümdeki bir kelimeye bağlı olmalı"); continue }
                } else if let pid = q.paragraphID, library.paragraphsByID[pid] == nil {
                    error(q.id, "bilinmeyen paragraf \(pid)")
                }
                if requireApproval && !q.approved { error(q.id, "kontrolcü onayı yok") }
            }

            // Seviye testi: 7 temel, 7 akademik, 6 alan.
            let levelPicked = LevelTest.pickQuestions(from: content.questions, wordsByID: library.wordsByID)
            for band in Band.allCases {
                let need = LevelTest.questionsPerBand[band] ?? 0
                let have = levelPicked.filter { $0.wordID.flatMap { library.wordsByID[$0] }?.band == band }.count
                if have < need { error(section.rawValue, "seviye testinde \(band.title) bandı için \(need) soru gerekli, \(have) var") }
            }

            // Hedef sayılar (uyarı).
            let targetWords = targetWordCounts[section] ?? 0
            if words.count < targetWords { warn(section.rawValue, "\(words.count)/\(targetWords) kelime") }
            if paragraphs.count < targetParagraphs { warn(section.rawValue, "\(paragraphs.count)/\(targetParagraphs) paragraf") }
            if paragraphs.count >= targetParagraphs {
                // En sık 40 kelime en az iki paragrafta geçmeli.
                for w in words.prefix(40) where w.paragraphIDs.count < 2 {
                    warn(w.id, "en sık 40 kelimeden; en az iki paragrafta geçmeli")
                }
            }
        }
        return issues
    }

    public static func errors(_ issues: [Issue]) -> [Issue] { issues.filter { $0.severity == .error } }
}

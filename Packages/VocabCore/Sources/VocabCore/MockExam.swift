import Foundation

/// Deneme sınavı soru türleri (FR-37). Metin ve sorular özgündür; ÖSYM sorusu kullanılmaz.
public enum MockQuestionKind: String, Codable, CaseIterable, Sendable {
    case vocabulary = "kelime"
    case grammar = "dilbilgisi"
    case cloze = "cloze"
    case sentenceCompletion = "cumle-tamamlama"
    case translationEnTr = "ceviri-en-tr"
    case translationTrEn = "ceviri-tr-en"
    case reading = "okuma"
    case dialogue = "diyalog"
    case restatement = "yakin-anlam"
    case paragraphCompletion = "paragraf-tamamlama"
    case irrelevant = "anlam-bozan"

    public var title: String {
        switch self {
        case .vocabulary: return "Kelime"
        case .grammar: return "Dil bilgisi"
        case .cloze: return "Paragraf boşluğu"
        case .sentenceCompletion: return "Cümle tamamlama"
        case .translationEnTr: return "Çeviri (İng→Tr)"
        case .translationTrEn: return "Çeviri (Tr→İng)"
        case .reading: return "Okuma"
        case .dialogue: return "Diyalog"
        case .restatement: return "Yakın anlam"
        case .paragraphCompletion: return "Paragraf tamamlama"
        case .irrelevant: return "Anlam bütünlüğü"
        }
    }

    /// Soru grubunun başındaki yönerge.
    public var instruction: String {
        switch self {
        case .vocabulary, .grammar:
            return "Bu sorularda, cümlede boş bırakılan yere uygun düşen sözcüğü ya da ifadeyi bulunuz."
        case .cloze:
            return "Aşağıdaki parçada numaralanmış yerlere uygun düşen sözcüğü ya da ifadeyi bulunuz."
        case .sentenceCompletion:
            return "Bu sorularda, verilen cümleyi uygun şekilde tamamlayan ifadeyi bulunuz."
        case .translationEnTr:
            return "Bu sorularda, verilen İngilizce cümleye anlamca en yakın Türkçe cümleyi bulunuz."
        case .translationTrEn:
            return "Bu sorularda, verilen Türkçe cümleye anlamca en yakın İngilizce cümleyi bulunuz."
        case .reading:
            return "Parçayı okuyup soruları parçaya göre yanıtlayınız."
        case .dialogue:
            return "Bu sorularda, karşılıklı konuşmada boş bırakılan yere uygun düşen ifadeyi bulunuz."
        case .restatement:
            return "Bu sorularda, verilen İngilizce cümleye anlamca en yakın cümleyi bulunuz."
        case .paragraphCompletion:
            return "Bu sorularda, parçada boş bırakılan yere, parçanın anlam bütünlüğünü sağlamak için getirilebilecek cümleyi bulunuz."
        case .irrelevant:
            return "Bu sorularda, cümleler sırasıyla okunduğunda parçanın anlam bütünlüğünü bozan cümleyi bulunuz."
        }
    }
}

public struct MockQuestion: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var number: Int
    public var prompt: String
    public var options: [String]
    public var answer: Int
    public var explanation: String

    public init(id: String, number: Int, prompt: String, options: [String], answer: Int, explanation: String) {
        self.id = id
        self.number = number
        self.prompt = prompt
        self.options = options
        self.answer = answer
        self.explanation = explanation
    }
}

public struct MockGroup: Codable, Hashable, Sendable {
    public var kind: MockQuestionKind
    /// Cloze ve okuma gruplarında ortak parça. Cloze boşlukları "(17) ----" biçimindedir.
    public var passage: String?
    public var questions: [MockQuestion]
}

public struct MockExam: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var section: ExamSection
    public var order: Int
    public var title: String
    public var minutes: Int
    /// Ücretsiz kullanıcıya açık mı.
    public var free: Bool
    public var version: String
    public var groups: [MockGroup]

    public var questions: [MockQuestion] { groups.flatMap(\.questions) }

    public func group(of questionID: String) -> MockGroup? {
        groups.first { $0.questions.contains { $0.id == questionID } }
    }

    /// Dosyadaki her sorunun türü.
    public var kindsByQuestionID: [String: MockQuestionKind] {
        var map: [String: MockQuestionKind] = [:]
        for g in groups { for q in g.questions { map[q.id] = g.kind } }
        return map
    }
}

/// Sınav biçimi: türlere göre soru sayısı, sırasıyla.
public enum MockExamFormat {
    public static let questionCount = 80
    public static let minutes = 180
    /// Her doğru yanıt 100/80 puan; yanlışlar doğruları götürmez.
    public static let pointsPerQuestion = 1.25

    public static func distribution(for section: ExamSection) -> [(MockQuestionKind, Int)] {
        switch section {
        case .yds:
            return [(.vocabulary, 6), (.grammar, 10), (.cloze, 10), (.sentenceCompletion, 10),
                    (.translationEnTr, 3), (.translationTrEn, 3), (.reading, 20), (.dialogue, 5),
                    (.restatement, 4), (.paragraphCompletion, 4), (.irrelevant, 5)]
        case .health, .science, .social:
            return [(.vocabulary, 6), (.grammar, 14), (.cloze, 10), (.sentenceCompletion, 11),
                    (.translationEnTr, 6), (.translationTrEn, 6), (.reading, 15),
                    (.paragraphCompletion, 6), (.irrelevant, 6)]
        }
    }
}

/// Bir deneme çözümünün sonucu.
public struct MockExamResult: Equatable, Sendable {
    public struct KindScore: Equatable, Sendable {
        public var kind: MockQuestionKind
        public var correct: Int
        public var total: Int
    }

    public var correct: Int
    public var wrong: Int
    public var empty: Int
    public var byKind: [KindScore]

    public var points: Double { Double(correct) * MockExamFormat.pointsPerQuestion }

    /// `answers`: soru kimliği → seçilen şık.
    public init(exam: MockExam, answers: [String: Int]) {
        var correct = 0, wrong = 0, empty = 0
        var byKind: [KindScore] = []
        for group in exam.groups {
            var kc = 0
            for q in group.questions {
                guard let a = answers[q.id] else { empty += 1; continue }
                if a == q.answer { correct += 1; kc += 1 } else { wrong += 1 }
            }
            if let i = byKind.firstIndex(where: { $0.kind == group.kind }) {
                byKind[i].correct += kc
                byKind[i].total += group.questions.count
            } else {
                byKind.append(KindScore(kind: group.kind, correct: kc, total: group.questions.count))
            }
        }
        self.correct = correct
        self.wrong = wrong
        self.empty = empty
        self.byKind = byKind
    }
}

public enum MockExamLoader {
    /// `directory/deneme` içindeki bütün denemeleri yükler; klasör yoksa boş döner.
    public static func load(from directory: URL) throws -> [MockExam] {
        let folder = directory.appendingPathComponent("deneme")
        guard let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else {
            return []
        }
        let decoder = JSONDecoder()
        return try files.filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .map { url in
                do { return try decoder.decode(MockExam.self, from: Data(contentsOf: url)) }
                catch { throw ContentError.decoding(url.lastPathComponent, error) }
            }
            .sorted { ($0.section.rawValue, $0.order) < ($1.section.rawValue, $1.order) }
    }
}

/// Doğru şıkkın uzunluğundan tahmin edilip edilemediğini ölçer.
public enum AnswerLength {
    /// Doğru şıkkın tek başına en uzun olduğu soruların oranı.
    public static func longestShare(_ items: [(options: [String], answer: Int)]) -> Double {
        guard !items.isEmpty else { return 0 }
        let hits = items.filter { item in
            guard item.options.indices.contains(item.answer) else { return false }
            let length = item.options[item.answer].count
            return !item.options.enumerated().contains { $0.offset != item.answer && $0.element.count >= length }
        }
        return Double(hits.count) / Double(items.count)
    }
}

public enum MockExamValidator {
    public static func problems(in exam: MockExam) -> [String] {
        var issues: [String] = []
        let qs = exam.questions
        if qs.count != MockExamFormat.questionCount { issues.append("\(exam.id): \(qs.count) soru var") }
        for (i, q) in qs.enumerated() where q.number != i + 1 {
            issues.append("\(exam.id): \(q.id) numarası \(q.number), beklenen \(i + 1)")
        }
        if Set(qs.map(\.id)).count != qs.count { issues.append("\(exam.id): tekrarlanan soru kimliği") }
        // Tür dağılımı.
        var counts: [(MockQuestionKind, Int)] = []
        for g in exam.groups {
            if let last = counts.last, last.0 == g.kind { counts[counts.count - 1].1 += g.questions.count }
            else { counts.append((g.kind, g.questions.count)) }
        }
        let expected = MockExamFormat.distribution(for: exam.section)
        if counts.map(\.0) != expected.map(\.0) || counts.map(\.1) != expected.map(\.1) {
            issues.append("\(exam.id): tür dağılımı \(counts.map { "\($0.0.rawValue)=\($0.1)" }) biçime uymuyor")
        }
        for g in exam.groups {
            switch g.kind {
            case .cloze:
                guard let p = g.passage else { issues.append("\(exam.id): cloze parçası yok"); break }
                for q in g.questions where !p.contains("(\(q.number))") {
                    issues.append("\(q.id): parçada (\(q.number)) boşluğu yok")
                }
            case .reading:
                if (g.passage ?? "").split(separator: " ").count < 80 { issues.append("\(exam.id): okuma parçası çok kısa") }
            default:
                if g.passage != nil { issues.append("\(exam.id): \(g.kind.rawValue) grubunda parça olmamalı") }
            }
            for q in g.questions {
                if q.options.count != 5 { issues.append("\(q.id): \(q.options.count) şık") }
                if !(0..<q.options.count).contains(q.answer) { issues.append("\(q.id): yanıt aralık dışında") }
                if Set(q.options.map { $0.lowercased() }).count != q.options.count { issues.append("\(q.id): aynı şık iki kez") }
                if q.options.contains(where: { $0.trimmingCharacters(in: .whitespaces).isEmpty }) { issues.append("\(q.id): boş şık") }
                if q.prompt.isEmpty && g.kind != .cloze && g.kind != .reading { issues.append("\(q.id): soru metni boş") }
                if q.explanation.isEmpty { issues.append("\(q.id): açıklama yok") }
            }
        }
        // Doğru şık uzunluğundan belli olmamalı: rastgele beklenti %20.
        let lengthShare = AnswerLength.longestShare(exam.groups.filter { $0.kind != .irrelevant }
            .flatMap(\.questions).map { ($0.options, $0.answer) })
        if lengthShare > 0.3 { issues.append("\(exam.id): doğru şık soruların %\(Int(lengthShare * 100)) kadarında en uzun şık") }
        // Yanıtlar şıklara dengeli dağılmalı.
        let byLetter = Dictionary(grouping: qs, by: \.answer).mapValues(\.count)
        for letter in 0..<5 where !(12...20).contains(byLetter[letter] ?? 0) {
            issues.append("\(exam.id): \(OptionLetters.letter(letter)) şıkkı \(byLetter[letter] ?? 0) kez doğru")
        }
        return issues
    }
}

public enum OptionLetters {
    public static func letter(_ index: Int) -> String {
        let letters = ["A", "B", "C", "D", "E"]
        return letters.indices.contains(index) ? letters[index] : "?"
    }
}

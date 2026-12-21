import Foundation

/// Tekrarlanabilir rastgelelik: aynı gün aynı sorular üretilir.
public struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    public init(seed: String) {
        var h: UInt64 = 1469598103934665603
        for b in seed.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        self.init(seed: h)
    }
    public mutating func next() -> UInt64 {
        state = state &+ 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

public enum ExerciseKind: String, Codable, Sendable, CaseIterable {
    case fillBlank = "bosluk"
    case synonym = "esAnlam"
    case translation = "ceviri"         // FR-20
    case connector = "baglac"           // FR-21
    case preposition = "edat"           // FR-22
    case comprehension = "anlama"       // FR-24: yanlışlarım listesinde anlama sorusu
    case mock = "deneme"                // FR-37: deneme sınavı sorusu

    public var title: String {
        switch self {
        case .fillBlank: return "Boşluk doldurma"
        case .synonym: return "Eş anlam"
        case .translation: return "Çeviri"
        case .connector: return "Bağlaç"
        case .preposition: return "Edat ve kalıp"
        case .comprehension: return "Anlama"
        case .mock: return "Deneme"
        }
    }
}

public struct Exercise: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var kind: ExerciseKind
    /// İçerik kelimesine bağlıysa kelime kimliği; çeviri, bağlaç ve edat sorularında boş.
    public var wordID: String
    public var prompt: String
    /// Boşluk doldurmada ipucu; edat sorusunda kalıbın Türkçesi.
    public var hint: String?
    public var options: [String]
    public var answerIndex: Int
    /// Yanıttan sonra gösterilen kısa Türkçe açıklama.
    public var explanation: String?
    /// Çeviri ve bağlaç sorusunda cümlenin geçtiği paragraf.
    public var paragraphID: String?

    public init(id: String, kind: ExerciseKind, wordID: String, prompt: String, hint: String?,
                options: [String], answerIndex: Int, explanation: String? = nil, paragraphID: String? = nil) {
        self.id = id
        self.kind = kind
        self.wordID = wordID
        self.prompt = prompt
        self.hint = hint
        self.options = options
        self.answerIndex = answerIndex
        self.explanation = explanation
        self.paragraphID = paragraphID
    }
}

/// Alıştırma soruları: örnek cümle ve kalıplardan otomatik üretilir (FR-08).
/// Çeldiriciler aynı bölümden ve aynı türden kelimelerdir.
public enum ExerciseGenerator {
    public static let blank = "_____"

    /// Cümlede kelimenin geçtiği biçimi (çekimli hali dahil) bulur.
    public static func occurrence(of word: String, in sentence: String) -> Range<String.Index>? {
        let lower = word.lowercased()
        var stems = [lower]
        if lower.count > 3 {
            if lower.hasSuffix("e") || lower.hasSuffix("y") { stems.append(String(lower.dropLast())) }
        }
        for stem in stems {
            let escaped = NSRegularExpression.escapedPattern(for: stem)
            let pattern = "\\b\(escaped)[a-z]*\\b"
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            let ns = sentence as NSString
            if let m = regex.firstMatch(in: sentence, range: NSRange(location: 0, length: ns.length)),
               let r = Range(m.range, in: sentence) {
                // Çok uzun ekleri (ör. "significantly" için "sign") kabul etme.
                if sentence[r].count - stem.count <= 4 { return r }
            }
        }
        return nil
    }

    /// Biri diğerinin eş anlamlısıysa ya da Türkçe anlamlarından biri ortaksa ("increase" ve "enhance":
    /// artırmak) iki kelime aynı soruda doğru cevap ve çeldirici olamaz; ikisi de doğru olabilir.
    static func interchangeable(_ a: Word, _ b: Word) -> Bool {
        let aw = a.word.lowercased(), bw = b.word.lowercased()
        if aw == bw { return true }
        if a.synonyms.contains(where: { $0.lowercased() == bw }) || b.synonyms.contains(where: { $0.lowercased() == aw }) {
            return true
        }
        let am = Set(a.meanings.map(normalizedMeaning)), bm = Set(b.meanings.map(normalizedMeaning))
        return !am.isDisjoint(with: bm)
    }

    static func normalizedMeaning(_ m: String) -> String {
        m.lowercased(with: Locale(identifier: "tr_TR"))
            .replacingOccurrences(of: #"\(.*?\)"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    static func fillBlank(for word: Word, pool: [Word], rng: inout SeededRandom) -> Exercise? {
        // Örnek cümle, yoksa kalıplardan biri.
        let sources: [Bilingual] = [word.example] + word.patterns
        guard let source = sources.first(where: { occurrence(of: word.word, in: $0.en) != nil }),
              let range = occurrence(of: word.word, in: source.en) else { return nil }
        let inflected = String(source.en[range]).lowercased() != word.word.lowercased()
        let distractors = pool
            .filter { $0.id != word.id && $0.partOfSpeech == word.partOfSpeech && !interchangeable($0, word) }
            .shuffled(using: &rng)
            .prefix(4)
            .map(\.word)
        guard distractors.count == 4 else { return nil }
        // Şıklar kök biçimindedir; cümlede çekimli biçim geçiyorsa bu, ipucunda belirtilir.
        var options = distractors + [word.word]
        options.shuffle(using: &rng)
        var prompt = source.en
        prompt.replaceSubrange(range, with: blank)
        return Exercise(id: "ex-\(word.id)-b", kind: .fillBlank, wordID: word.id, prompt: prompt,
                        hint: inflected ? "Boşluğa kelimenin uygun biçimi gelir." : nil,
                        options: options, answerIndex: options.firstIndex(of: word.word) ?? 0)
    }

    static func synonym(for word: Word, pool: [Word], rng: inout SeededRandom) -> Exercise? {
        guard let synonym = word.synonyms.shuffled(using: &rng).first else { return nil }
        let excluded = Set(([word.word] + word.synonyms).map { $0.lowercased() })
        let distractors = pool
            .filter { $0.id != word.id && $0.partOfSpeech == word.partOfSpeech && !excluded.contains($0.word.lowercased())
                && !$0.synonyms.contains(where: { $0.lowercased() == synonym.lowercased() }) }
            .shuffled(using: &rng)
            .prefix(4)
            .map(\.word)
        guard distractors.count == 4 else { return nil }
        var options = distractors + [synonym]
        options.shuffle(using: &rng)
        return Exercise(id: "ex-\(word.id)-s", kind: .synonym, wordID: word.id,
                        prompt: "“\(word.word)” kelimesine anlamca en yakın seçenek hangisidir?", hint: nil,
                        options: options, answerIndex: options.firstIndex(of: synonym) ?? 0)
    }

    /// - Parameters:
    ///   - focus: öncelikli kelimeler (bugünün yeni kelimeleri ve öğrenilmekte olanlar).
    ///   - pool: bölümdeki bütün kelimeler (çeldiriciler buradan).
    public static func make(count: Int, focus: [Word], pool: [Word], seed: String) -> [Exercise] {
        var rng = SeededRandom(seed: seed)
        var candidates = focus
        let extra = pool.filter { w in !focus.contains(where: { $0.id == w.id }) }.shuffled(using: &rng)
        candidates += extra
        var result: [Exercise] = []
        var useSynonym = false
        for word in candidates where result.count < count {
            let first = useSynonym ? synonym(for: word, pool: pool, rng: &rng) : fillBlank(for: word, pool: pool, rng: &rng)
            let second = useSynonym ? fillBlank(for: word, pool: pool, rng: &rng) : synonym(for: word, pool: pool, rng: &rng)
            if let ex = first ?? second {
                result.append(ex)
                useSynonym.toggle()
            }
        }
        return result
    }
}

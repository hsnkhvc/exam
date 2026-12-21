import Foundation

// Sınav soru tiplerine yaklaşan alıştırmalar (FR-20, FR-21, FR-22). Hepsi mevcut içerikten üretilir;
// yeni içerik yazılmaz.

// MARK: - Bağlaçlar (FR-21)

public enum ConnectorCatalog {
    /// Anlam grubu. Aynı gruptan iki bağlaç aynı soruda doğru cevap ve çeldirici olamaz.
    public enum Group: String, Sendable, CaseIterable {
        case contrast, result, addition, condition, time, cause, example, emphasis, alternative, purpose

        public var explanation: String {
            switch self {
            case .contrast: return "Karşıtlık ya da beklenmedik bir durum bildirir."
            case .result: return "Sonuç bildirir."
            case .addition: return "Ekleme bildirir."
            case .condition: return "Koşul bildirir."
            case .time: return "Zaman bildirir."
            case .cause: return "Neden bildirir."
            case .example: return "Örnek verir."
            case .emphasis: return "Açıklama ya da vurgu bildirir."
            case .alternative: return "Bir şeyin yerine ötekini koyar."
            case .purpose: return "Amaç bildirir."
            }
        }
    }

    /// Cümledeki görevi. Şıklar aynı görevden seçilir; böylece yalnızca anlam belirleyici olur.
    public enum Slot: Sendable {
        case adverb         // However, ... / ...; therefore, ...
        case subordinator   // although + yan cümle
        case preposition    // despite + isim öbeği
    }

    public struct Entry: Sendable, Equatable {
        public var text: String
        public var group: Group
        public var slot: Slot
        public var tr: String
        /// false: yalnızca çeldirici olur (birden çok anlamı olan ya da sınavda nadir bağlaçlar).
        public var askable: Bool
    }

    private static func e(_ text: String, _ group: Group, _ slot: Slot, _ tr: String, askable: Bool = true) -> Entry {
        Entry(text: text, group: group, slot: slot, tr: tr, askable: askable)
    }

    /// "while", "since", "as", "so", "yet" gibi birden çok anlamı olanlar bilerek listede yok.
    public static let entries: [Entry] = [
        e("however", .contrast, .adverb, "ancak"),
        e("nevertheless", .contrast, .adverb, "yine de"),
        e("nonetheless", .contrast, .adverb, "yine de"),
        e("on the contrary", .contrast, .adverb, "tam tersine"),
        e("by contrast", .contrast, .adverb, "buna karşılık"),
        e("in contrast", .contrast, .adverb, "buna karşılık"),
        e("conversely", .contrast, .adverb, "tersine"),
        e("therefore", .result, .adverb, "bu nedenle"),
        e("thus", .result, .adverb, "böylece, bu yüzden"),
        e("hence", .result, .adverb, "bu yüzden"),
        e("consequently", .result, .adverb, "sonuç olarak"),
        e("as a result", .result, .adverb, "sonuç olarak"),
        e("accordingly", .result, .adverb, "buna göre"),
        e("moreover", .addition, .adverb, "üstelik"),
        e("furthermore", .addition, .adverb, "ayrıca"),
        e("in addition", .addition, .adverb, "buna ek olarak"),
        e("additionally", .addition, .adverb, "ek olarak"),
        e("likewise", .addition, .adverb, "aynı şekilde"),
        e("similarly", .addition, .adverb, "benzer şekilde"),
        e("for example", .example, .adverb, "örneğin"),
        e("for instance", .example, .adverb, "örneğin"),
        e("namely", .emphasis, .adverb, "yani"),
        e("in other words", .emphasis, .adverb, "başka bir deyişle"),
        e("in fact", .emphasis, .adverb, "aslında"),
        e("meanwhile", .time, .adverb, "bu arada", askable: false),
        e("subsequently", .time, .adverb, "ardından", askable: false),
        e("otherwise", .condition, .adverb, "aksi takdirde", askable: false),

        e("although", .contrast, .subordinator, "-e rağmen, -se de"),
        e("though", .contrast, .subordinator, "-se de"),
        e("even though", .contrast, .subordinator, "-diği hâlde"),
        e("whereas", .contrast, .subordinator, "oysa, -iken"),
        e("because", .cause, .subordinator, "çünkü"),
        e("unless", .condition, .subordinator, "-medikçe"),
        e("provided that", .condition, .subordinator, "-mek şartıyla"),
        e("as long as", .condition, .subordinator, "-diği sürece"),
        e("until", .time, .subordinator, "-e kadar", askable: false),
        e("as soon as", .time, .subordinator, "-ir -mez", askable: false),
        e("so that", .purpose, .subordinator, "-sin diye", askable: false),

        e("despite", .contrast, .preposition, "-e rağmen"),
        e("in spite of", .contrast, .preposition, "-e rağmen"),
        e("notwithstanding", .contrast, .preposition, "-e rağmen"),
        e("regardless of", .contrast, .preposition, "-e bakmaksızın"),
        e("because of", .cause, .preposition, "yüzünden"),
        e("due to", .cause, .preposition, "nedeniyle"),
        e("owing to", .cause, .preposition, "nedeniyle"),
        e("such as", .example, .preposition, "gibi"),
        e("rather than", .alternative, .preposition, "-den ziyade"),
        e("instead of", .alternative, .preposition, "yerine"),
        e("in addition to", .addition, .preposition, "-e ek olarak", askable: false),
        e("according to", .emphasis, .preposition, "-e göre", askable: false),
        e("in terms of", .emphasis, .preposition, "açısından", askable: false),
    ]

    public struct Hit {
        public var entry: Entry
        public var range: Range<String.Index>
    }

    /// Cümledeki bağlaçlar; uzun biçim önce ("even though" içindeki "though" ayrıca sayılmaz).
    public static func hits(in sentence: String) -> [Hit] {
        var result: [Hit] = []
        let ns = sentence as NSString
        for entry in entries.sorted(by: { $0.text.count > $1.text.count }) {
            let pattern = "(?<![A-Za-z])\(NSRegularExpression.escapedPattern(for: entry.text))(?![A-Za-z])"
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            for m in regex.matches(in: sentence, range: NSRange(location: 0, length: ns.length)) {
                guard let r = Range(m.range, in: sentence), !result.contains(where: { $0.range.overlaps(r) }) else { continue }
                result.append(Hit(entry: entry, range: r))
            }
        }
        return result.sorted { $0.range.lowerBound < $1.range.lowerBound }
    }
}

// MARK: - Üreticiler

public enum PracticeGenerator {
    public static let blank = ExerciseGenerator.blank

    /// Kaynak cümle: paragraf cümlesi ya da kelimenin örnek cümlesi.
    public struct SourceSentence: Sendable {
        public var key: String
        public var text: Bilingual
        public var paragraphID: String?
        /// Paragrafta önceki cümle: cümle başındaki bağlaç ona bağlanır, bağlam için soruda gösterilir.
        public var previous: String?
        public init(key: String, text: Bilingual, paragraphID: String?, previous: String? = nil) {
            self.key = key
            self.text = text
            self.paragraphID = paragraphID
            self.previous = previous
        }
    }

    public static func sentences(paragraphs: [Paragraph], words: [Word]) -> [SourceSentence] {
        var result: [SourceSentence] = []
        for p in paragraphs {
            for (i, s) in p.sentences.enumerated() {
                result.append(SourceSentence(key: "\(p.id)-\(i)", text: s, paragraphID: p.id,
                                             previous: i > 0 ? p.sentences[i - 1].en : nil))
            }
        }
        for w in words {
            result.append(SourceSentence(key: w.id, text: w.example, paragraphID: nil))
        }
        return result
    }

    private static func capitalizedFirst(_ s: String) -> String {
        guard let f = s.first else { return s }
        return f.uppercased() + s.dropFirst()
    }

    /// FR-21: cümledeki bağlaç boşaltılır; şıklar aynı görevden, farklı anlam grubundan seçilir.
    public static func connectors(from sources: [SourceSentence], count: Int, seed: String) -> [Exercise] {
        var rng = SeededRandom(seed: seed)
        var result: [Exercise] = []
        var usedConnectors: [String: Int] = [:]
        for source in sources.shuffled(using: &rng) where result.count < count {
            let sentence = source.text.en
            let hits = ConnectorCatalog.hits(in: sentence)
            guard let hit = hits.filter({ $0.entry.askable }).shuffled(using: &rng).first else { continue }
            // Aynı bağlaç bir oturumda en çok iki kez sorulur; "however" her soruyu kaplamasın.
            guard usedConnectors[hit.entry.text, default: 0] < 2 else { continue }
            let inSentence = Set(hits.map { $0.entry.text })
            let distractors = ConnectorCatalog.entries
                .filter { $0.slot == hit.entry.slot && $0.group != hit.entry.group && !inSentence.contains($0.text) }
                .shuffled(using: &rng)
                .prefix(4)
            guard distractors.count == 4 else { continue }
            let atStart = sentence[sentence.startIndex..<hit.range.lowerBound].allSatisfy { !$0.isLetter }
            // Cümle başındaki "However," gibi bağlaçlar önceki cümleye bağlanır; önceki cümle yoksa
            // hangi bağlacın doğru olduğu anlaşılamaz.
            let needsContext = atStart && hit.entry.slot == .adverb
            if needsContext && source.previous == nil { continue }
            let shape: (String) -> String = { atStart ? capitalizedFirst($0) : $0 }
            var options = distractors.map { shape($0.text) } + [shape(hit.entry.text)]
            options.shuffle(using: &rng)
            var prompt = sentence
            prompt.replaceSubrange(hit.range, with: blank)
            if needsContext, let previous = source.previous { prompt = previous + " " + prompt }
            usedConnectors[hit.entry.text, default: 0] += 1
            result.append(Exercise(
                id: "cj-\(source.key)", kind: .connector, wordID: "", prompt: prompt, hint: nil,
                options: options, answerIndex: options.firstIndex(of: shape(hit.entry.text)) ?? 0,
                explanation: "\(hit.entry.text): \(hit.entry.tr). \(hit.entry.group.explanation)",
                paragraphID: source.paragraphID))
        }
        return result
    }

    // MARK: Edat ve kalıp (FR-22)

    public static let prepositions = ["on", "to", "for", "of", "in", "with", "from", "at", "by"]

    /// Birden çok edatla doğru olan ya da edatı kalıba sıkı bağlı olmayan kelimeler (elle tutulan liste).
    public static let prepositionExclusions: Set<String> = [
        "agree", "approach", "breathe", "copy", "crucial", "essential", "important", "vital", "incentive",
        "responsible", "suitable", "relevant", "useful", "necessary", "sensitive", "typical", "key", "good",
        "bad", "compare", "consist", "result", "apply", "concerned", "familiar", "differ", "provide",
        "close", "similar", "angry", "happy", "anxious", "worried", "independent", "free",
        // Hareket, değişim ve iletişim kelimeleri birden çok edatla doğru olur ("spread to/from",
        // "increase in/of", "talk to/with").
        "talk", "speak", "meet", "write", "read", "look", "listen", "spread", "increase", "decrease", "rise",
        "fall", "drop", "decline", "growth", "reduction", "change", "shift", "move", "travel", "return",
        "arrive", "migrate", "transfer", "work", "live", "stay", "come", "go", "run", "deal", "benefit",
        "focus", "invest", "argue", "fight", "struggle", "share", "connect", "link", "contact", "refer",
        "point", "turn", "lead", "join", "prepare", "search", "wait", "pay", "charge", "apologise",
    ]

    public struct PrepositionItem: Sendable, Equatable {
        public var wordID: String
        public var head: String
        public var pattern: Bilingual
        public var preposition: String
        public var index: Int
    }

    /// Tek edatlı, en az iki kelimeli ve edatı doğrudan kelimeden sonra gelen kalıplar.
    /// Aynı kelime içerikte başka bir edatla da geçiyorsa (ör. "compete with" ve "compete for") elenir.
    public static func prepositionItems(in words: [Word], allWords: [Word]) -> [PrepositionItem] {
        let verbs = Set(allWords.filter { $0.partOfSpeech == "verb" }.map { $0.word.lowercased() })
            .union(["be", "do", "make", "have", "see", "take", "get", "go"])
        func items(_ list: [Word]) -> [PrepositionItem] {
            var out: [PrepositionItem] = []
            for w in list {
                let head = w.word.lowercased()
                guard !head.contains(" "), !prepositionExclusions.contains(head) else { continue }
                let stem = head.count > 4 && (head.hasSuffix("e") || head.hasSuffix("y")) ? String(head.dropLast()) : head
                for (k, p) in w.patterns.enumerated() {
                    let tokens = p.en.split(separator: " ").map { $0.lowercased().trimmingCharacters(in: .punctuationCharacters) }
                    let idx = tokens.indices.filter { prepositions.contains(tokens[$0]) }
                    guard tokens.count >= 2, idx.count == 1, let i = idx.first, i > 0, tokens[i - 1].hasPrefix(stem) else { continue }
                    // "allow to evaporate": to + fiil, edat değil.
                    if tokens[i] == "to", i + 1 < tokens.count, verbs.contains(tokens[i + 1]) { continue }
                    out.append(PrepositionItem(wordID: w.id, head: head, pattern: p, preposition: tokens[i], index: k))
                }
            }
            return out
        }
        var prepsByHead: [String: Set<String>] = [:]
        for item in items(allWords) { prepsByHead[item.head, default: []].insert(item.preposition) }
        return items(words).filter { (prepsByHead[$0.head]?.count ?? 0) <= 1 }
    }

    public static func prepositionExercises(words: [Word], allWords: [Word], count: Int, seed: String,
                                            showHint: Bool = true) -> [Exercise] {
        var rng = SeededRandom(seed: seed)
        var result: [Exercise] = []
        var ofCount = 0
        for item in prepositionItems(in: words, allWords: allWords).shuffled(using: &rng) where result.count < count {
            // "of" kalıpları çok ve kolay: bir oturumun en çok üçte biri.
            if item.preposition == "of" {
                guard ofCount < max(1, count / 3) else { continue }
                ofCount += 1
            }
            let words = item.pattern.en.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
            guard let pos = words.firstIndex(where: { $0.lowercased().trimmingCharacters(in: .punctuationCharacters) == item.preposition })
            else { continue }
            var blanked = words
            blanked[pos] = blank
            let distractors = prepositions.filter { $0 != item.preposition }.shuffled(using: &rng).prefix(4)
            var options = Array(distractors) + [item.preposition]
            options.shuffle(using: &rng)
            result.append(Exercise(
                id: "pp-\(item.wordID)-\(item.index)", kind: .preposition, wordID: item.wordID,
                prompt: blanked.joined(separator: " "), hint: showHint ? item.pattern.tr : nil,
                options: options, answerIndex: options.firstIndex(of: item.preposition) ?? 0,
                explanation: "\(item.pattern.en): \(item.pattern.tr)"))
        }
        return result
    }

    // MARK: Çeviri (FR-20)

    public static let minimumTranslationWords = 5
    public static let maximumLengthDifference = 0.30

    struct TranslationSentence {
        var paragraphID: String
        var index: Int
        var text: Bilingual
        var targets: Set<String>
    }

    static func translationSentences(_ paragraphs: [Paragraph]) -> [TranslationSentence] {
        paragraphs.flatMap { p in
            p.sentences.enumerated().compactMap { i, s -> TranslationSentence? in
                let words = s.en.split { !$0.isLetter }.count
                guard words >= minimumTranslationWords, !s.tr.isEmpty else { return nil }
                let targets = Set(Highlighter.matches(in: s.en, targets: p.targets).map(\.wordID))
                return TranslationSentence(paragraphID: p.id, index: i, text: s, targets: targets)
            }
        }
    }

    /// FR-20: soru yalnızca okunan paragraflardan; çeldiriciler erişilebilir paragrafların öteki
    /// cümlelerinden. Çeldiricilerin uzunluğu doğru şıktan en çok %30 farklıdır; aynı hedef kelimeyi
    /// içerenler önce seçilir. Yönler sırayla değişir: İngilizce→Türkçe, Türkçe→İngilizce.
    public static func translations(read: [Paragraph], pool: [Paragraph], count: Int, seed: String,
                                    startWithEnglish: Bool = true) -> [Exercise] {
        var rng = SeededRandom(seed: seed)
        let questions = translationSentences(read).shuffled(using: &rng)
        let candidates = translationSentences(pool)
        var result: [Exercise] = []
        var english = startWithEnglish
        for q in questions where result.count < count {
            let answer = english ? q.text.tr : q.text.en
            func optionText(_ s: TranslationSentence) -> String { english ? s.text.tr : s.text.en }
            let close = candidates.filter { c in
                guard !(c.paragraphID == q.paragraphID && c.index == q.index) else { return false }
                let text = optionText(c)
                guard text != answer else { return false }
                let diff = abs(Double(text.count - answer.count)) / Double(answer.count)
                return diff <= maximumLengthDifference
            }
            let shared = close.filter { !$0.targets.isDisjoint(with: q.targets) }.shuffled(using: &rng)
            let others = close.filter { $0.targets.isDisjoint(with: q.targets) }.shuffled(using: &rng)
            var picked: [String] = []
            for c in shared + others where picked.count < 4 {
                let t = optionText(c)
                if !picked.contains(t) { picked.append(t) }
            }
            guard picked.count == 4 else { continue }
            var options = picked + [answer]
            options.shuffle(using: &rng)
            result.append(Exercise(
                id: "tr-\(q.paragraphID)-\(q.index)-\(english ? "en" : "tr")", kind: .translation, wordID: "",
                prompt: english ? q.text.en : q.text.tr,
                hint: english ? "En uygun Türkçe karşılığı seç." : "En uygun İngilizce karşılığı seç.",
                options: options, answerIndex: options.firstIndex(of: answer) ?? 0,
                explanation: nil, paragraphID: q.paragraphID))
            english.toggle()
        }
        return result
    }
}

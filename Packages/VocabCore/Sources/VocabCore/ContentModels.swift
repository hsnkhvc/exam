import Foundation

/// Uygulamanın dört bölümü (FR-01).
public enum ExamSection: String, Codable, CaseIterable, Identifiable, Sendable {
    case health = "saglik"
    case science = "fen"
    case social = "sosyal"
    case yds = "yds"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .health: return "YÖKDİL Sağlık"
        case .science: return "YÖKDİL Fen"
        case .social: return "YÖKDİL Sosyal"
        case .yds: return "Genel YDS"
        }
    }

    /// Paragraf etiketi, ör. "HEALTH SCIENCES · READING 01".
    public var readingLabel: String {
        switch self {
        case .health: return "HEALTH SCIENCES"
        case .science: return "SCIENCE"
        case .social: return "SOCIAL SCIENCES"
        case .yds: return "GENERAL ACADEMIC"
        }
    }

    public var symbolName: String {
        switch self {
        case .health: return "cross.case"
        case .science: return "atom"
        case .social: return "person.3"
        case .yds: return "book"
        }
    }
}

/// Kelime bantları: seviye testi ve plan sırası bunlara göre işler (FR-02).
public enum Band: String, Codable, CaseIterable, Sendable, Comparable {
    case basic = "temel"
    case academic = "akademik"
    case field = "alan"

    public var order: Int {
        switch self {
        case .basic: return 0
        case .academic: return 1
        case .field: return 2
        }
    }

    public var title: String {
        switch self {
        case .basic: return "Temel"
        case .academic: return "Akademik"
        case .field: return "Alan terimi"
        }
    }

    public static func < (lhs: Band, rhs: Band) -> Bool { lhs.order < rhs.order }
}

public struct Bilingual: Codable, Hashable, Sendable {
    public var en: String
    public var tr: String
    public init(en: String, tr: String) {
        self.en = en
        self.tr = tr
    }
}

public struct Word: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var section: ExamSection
    public var band: Band
    public var word: String
    public var partOfSpeech: String
    public var meanings: [String]
    public var patterns: [Bilingual]
    public var example: Bilingual
    public var synonyms: [String]
    public var paragraphIDs: [String]
    public var rank: Int
    public var approved: Bool

    enum CodingKeys: String, CodingKey {
        case id, band, word, meanings, patterns, example, synonyms, rank, approved
        case partOfSpeech = "pos"
        case paragraphIDs = "paragraphs"
        case section
    }

    public init(id: String, section: ExamSection, band: Band, word: String, partOfSpeech: String,
                meanings: [String], patterns: [Bilingual], example: Bilingual, synonyms: [String] = [],
                paragraphIDs: [String] = [], rank: Int, approved: Bool = false) {
        self.id = id
        self.section = section
        self.band = band
        self.word = word
        self.partOfSpeech = partOfSpeech
        self.meanings = meanings
        self.patterns = patterns
        self.example = example
        self.synonyms = synonyms
        self.paragraphIDs = paragraphIDs
        self.rank = rank
        self.approved = approved
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        // Bölüm dosya düzeyinde tutulur; kayıt içinde yoksa yükleyici doldurur.
        section = try c.decodeIfPresent(ExamSection.self, forKey: .section) ?? .yds
        band = try c.decode(Band.self, forKey: .band)
        word = try c.decode(String.self, forKey: .word)
        partOfSpeech = try c.decode(String.self, forKey: .partOfSpeech)
        meanings = try c.decode([String].self, forKey: .meanings)
        patterns = try c.decodeIfPresent([Bilingual].self, forKey: .patterns) ?? []
        example = try c.decode(Bilingual.self, forKey: .example)
        synonyms = try c.decodeIfPresent([String].self, forKey: .synonyms) ?? []
        paragraphIDs = try c.decodeIfPresent([String].self, forKey: .paragraphIDs) ?? []
        rank = try c.decode(Int.self, forKey: .rank)
        approved = try c.decodeIfPresent(Bool.self, forKey: .approved) ?? false
    }

    public var primaryMeaning: String { meanings.first ?? "" }

    public var partOfSpeechTitle: String {
        switch partOfSpeech {
        case "noun": return "isim"
        case "verb": return "fiil"
        case "adjective": return "sıfat"
        case "adverb": return "zarf"
        case "preposition": return "edat"
        case "conjunction": return "bağlaç"
        default: return partOfSpeech
        }
    }
}

/// Paragrafta işaretlenecek hedef kelime: kelime kimliği ve metinde geçtiği biçim.
public struct TargetWord: Codable, Hashable, Sendable {
    public var wordID: String
    public var form: String
    enum CodingKeys: String, CodingKey {
        case wordID = "word"
        case form
    }
    public init(wordID: String, form: String) {
        self.wordID = wordID
        self.form = form
    }
}

public struct Paragraph: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var section: ExamSection
    public var order: Int
    public var title: String
    public var sentences: [Bilingual]
    public var targets: [TargetWord]
    public var questionIDs: [String]
    public var approved: Bool

    enum CodingKeys: String, CodingKey {
        case id, section, order, title, sentences, targets, approved
        case questionIDs = "questions"
    }

    public init(id: String, section: ExamSection, order: Int, title: String, sentences: [Bilingual],
                targets: [TargetWord], questionIDs: [String], approved: Bool = false) {
        self.id = id
        self.section = section
        self.order = order
        self.title = title
        self.sentences = sentences
        self.targets = targets
        self.questionIDs = questionIDs
        self.approved = approved
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        section = try c.decodeIfPresent(ExamSection.self, forKey: .section) ?? .yds
        order = try c.decode(Int.self, forKey: .order)
        title = try c.decode(String.self, forKey: .title)
        sentences = try c.decode([Bilingual].self, forKey: .sentences)
        targets = try c.decodeIfPresent([TargetWord].self, forKey: .targets) ?? []
        questionIDs = try c.decodeIfPresent([String].self, forKey: .questionIDs) ?? []
        approved = try c.decodeIfPresent(Bool.self, forKey: .approved) ?? false
    }

    /// "HEALTH SCIENCES · READING 01"
    public var label: String { "\(section.readingLabel) · READING \(String(format: "%02d", order))" }

    public var englishText: String { sentences.map(\.en).joined(separator: " ") }

    public var wordCount: Int {
        englishText.split(whereSeparator: { $0.isWhitespace }).count
    }
}

public enum QuestionKind: String, Codable, Sendable {
    case mainIdea = "anaFikir"
    case inference = "cikarim"
    case context = "baglam"
    case level = "seviye"

    public var title: String {
        switch self {
        case .mainIdea: return "Ana fikir"
        case .inference: return "Çıkarım"
        case .context: return "Bağlamda anlam"
        case .level: return "Seviye"
        }
    }
}

public struct Question: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var kind: QuestionKind
    public var paragraphID: String?
    public var wordID: String?
    public var text: String
    public var options: [String]
    public var answerIndex: Int
    public var explanation: String
    public var approved: Bool

    enum CodingKeys: String, CodingKey {
        case id, kind, text, options, explanation, approved
        case paragraphID = "paragraph"
        case wordID = "word"
        case answerIndex = "answer"
    }

    public init(id: String, kind: QuestionKind, paragraphID: String? = nil, wordID: String? = nil,
                text: String, options: [String], answerIndex: Int, explanation: String, approved: Bool = false) {
        self.id = id
        self.kind = kind
        self.paragraphID = paragraphID
        self.wordID = wordID
        self.text = text
        self.options = options
        self.answerIndex = answerIndex
        self.explanation = explanation
        self.approved = approved
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        kind = try c.decode(QuestionKind.self, forKey: .kind)
        paragraphID = try c.decodeIfPresent(String.self, forKey: .paragraphID)
        wordID = try c.decodeIfPresent(String.self, forKey: .wordID)
        text = try c.decode(String.self, forKey: .text)
        options = try c.decode([String].self, forKey: .options)
        answerIndex = try c.decode(Int.self, forKey: .answerIndex)
        explanation = try c.decodeIfPresent(String.self, forKey: .explanation) ?? ""
        approved = try c.decodeIfPresent(Bool.self, forKey: .approved) ?? false
    }

    public var correctOption: String { options[answerIndex] }
}

/// Bir bölümün içerik dosyası (Content/<bölüm>.json).
public struct SectionContent: Codable, Sendable {
    public var version: String
    public var section: ExamSection
    public var words: [Word]
    public var paragraphs: [Paragraph]
    public var questions: [Question]

    public init(version: String, section: ExamSection, words: [Word], paragraphs: [Paragraph], questions: [Question]) {
        self.version = version
        self.section = section
        self.words = words
        self.paragraphs = paragraphs
        self.questions = questions
    }

    /// Dosyadaki bölüm bilgisini kayıtlara yayar ve sıralar.
    public func normalized() -> SectionContent {
        var copy = self
        copy.words = words.map { var w = $0; w.section = section; return w }.sorted { $0.rank < $1.rank }
        copy.paragraphs = paragraphs.map { var p = $0; p.section = section; return p }.sorted { $0.order < $1.order }
        return copy
    }
}

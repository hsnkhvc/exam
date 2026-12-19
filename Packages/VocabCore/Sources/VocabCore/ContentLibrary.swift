import Foundation

public enum ContentError: Error, CustomStringConvertible {
    case missingFile(String)
    case decoding(String, Error)

    public var description: String {
        switch self {
        case .missingFile(let name): return "İçerik dosyası bulunamadı: \(name)"
        case .decoding(let name, let error): return "İçerik dosyası okunamadı (\(name)): \(error)"
        }
    }
}

/// Uygulama paketindeki salt okunur içerik (FR-12: tamamı çevrimdışı).
public final class ContentLibrary: @unchecked Sendable {
    public let sections: [ExamSection: SectionContent]
    public let wordsByID: [String: Word]
    public let paragraphsByID: [String: Paragraph]
    public let questionsByID: [String: Question]
    /// Bölüm dosyalarındaki sürümlerin birleşimi, ör. "saglik:2026.12.19 fen:2026.12.19".
    public let version: String

    public init(sections: [SectionContent]) {
        var map: [ExamSection: SectionContent] = [:]
        var words: [String: Word] = [:]
        var paragraphs: [String: Paragraph] = [:]
        var questions: [String: Question] = [:]
        for raw in sections {
            let s = raw.normalized()
            map[s.section] = s
            for w in s.words { words[w.id] = w }
            for p in s.paragraphs { paragraphs[p.id] = p }
            for q in s.questions { questions[q.id] = q }
        }
        self.sections = map
        self.wordsByID = words
        self.paragraphsByID = paragraphs
        self.questionsByID = questions
        self.version = ExamSection.allCases.compactMap { sec in map[sec].map { "\(sec.rawValue):\($0.version)" } }
            .joined(separator: " ")
    }

    /// `directory` içindeki <bölüm>.json dosyalarını yükler.
    public static func load(from directory: URL) throws -> ContentLibrary {
        let decoder = JSONDecoder()
        var result: [SectionContent] = []
        for section in ExamSection.allCases {
            let url = directory.appendingPathComponent("\(section.rawValue).json")
            guard let data = try? Data(contentsOf: url) else { throw ContentError.missingFile(url.lastPathComponent) }
            do {
                result.append(try decoder.decode(SectionContent.self, from: data))
            } catch {
                throw ContentError.decoding(url.lastPathComponent, error)
            }
        }
        return ContentLibrary(sections: result)
    }

    public func words(in section: ExamSection) -> [Word] { sections[section]?.words ?? [] }
    public func paragraphs(in section: ExamSection) -> [Paragraph] { sections[section]?.paragraphs ?? [] }
    public func questions(in section: ExamSection) -> [Question] { sections[section]?.questions ?? [] }

    public func questions(for paragraph: Paragraph) -> [Question] {
        paragraph.questionIDs.compactMap { questionsByID[$0] }
    }

    public func paragraphs(containing wordID: String) -> [Paragraph] {
        guard let word = wordsByID[wordID] else { return [] }
        return word.paragraphIDs.compactMap { paragraphsByID[$0] }
    }

    /// Kelime listemizde, kök biçimiyle eşleşen kayıt (FR-11 / T-06). Önce verilen bölüme bakar.
    public func word(matching text: String, preferring section: ExamSection?) -> Word? {
        let key = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return nil }
        let ordered = (section.map { [$0] } ?? []) + ExamSection.allCases.filter { $0 != section }
        for sec in ordered {
            if let w = words(in: sec).first(where: { $0.word.lowercased() == key }) { return w }
        }
        return nil
    }

    /// Bütün bölümlerdeki kelimelerin küçük harfli biçimleri (kök bulmada tercih için).
    public lazy var knownLemmas: Set<String> = Set(wordsByID.values.map { $0.word.lowercased() })
}

import Foundation
@testable import VocabCore

enum Fixtures {
    static func word(_ id: String, _ band: Band, rank: Int, word: String? = nil, pos: String = "noun",
                     synonyms: [String] = [], example: String? = nil) -> Word {
        let w = word ?? id
        return Word(id: id, section: .health, band: band, word: w, partOfSpeech: pos, meanings: ["anlam-\(id)"],
                    patterns: [Bilingual(en: "a \(w) of", tr: "kalıp"), Bilingual(en: "the \(w)", tr: "kalıp")],
                    example: Bilingual(en: example ?? "This is a \(w) here.", tr: "Örnek."), synonyms: synonyms, rank: rank)
    }

    /// 600 kelimelik bir bölüm: 200 temel, 200 akademik, 200 alan.
    static func section(count: Int = 600) -> [Word] {
        (0..<count).map { i in
            let band: Band = i < count / 3 ? .basic : (i < 2 * count / 3 ? .academic : .field)
            return word(String(format: "w%04d", i), band, rank: i + 1)
        }
    }

    static var contentDirectory: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Content")
    }

    static func day(_ iso: String) -> Day { Day(iso: iso)! }
}

import Foundation

/// Paragraf cümlelerinde hedef kelimelerin yerleri (FR-04).
public enum Highlighter {
    public struct Match: Equatable {
        public var range: Range<String.Index>
        public var wordID: String
    }

    public static func matches(in sentence: String, targets: [TargetWord]) -> [Match] {
        var result: [Match] = []
        let ns = sentence as NSString
        // Uzun biçimler önce: "blood pressure" ile "pressure" çakışmasın.
        for t in targets.sorted(by: { $0.form.count > $1.form.count }) {
            let pattern = "(?<![A-Za-z])\(NSRegularExpression.escapedPattern(for: t.form))(?![A-Za-z])"
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            for m in regex.matches(in: sentence, range: NSRange(location: 0, length: ns.length)) {
                guard let r = Range(m.range, in: sentence) else { continue }
                if result.contains(where: { $0.range.overlaps(r) }) { continue }
                result.append(Match(range: r, wordID: t.wordID))
            }
        }
        return result.sorted { $0.range.lowerBound < $1.range.lowerBound }
    }

    /// Hedef dışında kalan, dokunulup kişisel listeye eklenebilecek kelimeler.
    /// En az iki Latin harfi; kelime içi kesme işareti ve tire korunur ("long-term", "children's" → "children").
    public struct Span: Equatable {
        public var range: Range<String.Index>
        public var text: String
        /// Cümle başında değilken büyük harfle başlıyor ya da tamamı büyük harf: özel ad ya da kısaltma olabilir.
        public var isProperNounLike: Bool
    }

    private static let wordRegex = try! NSRegularExpression(pattern: "[A-Za-z]+(?:[-'’][A-Za-z]+)*")

    public static func otherWords(in sentence: String, excluding targets: [Match]) -> [Span] {
        let ns = sentence as NSString
        var result: [Span] = []
        var isFirst = true
        for m in wordRegex.matches(in: sentence, range: NSRange(location: 0, length: ns.length)) {
            guard var r = Range(m.range, in: sentence) else { continue }
            defer { isFirst = false }
            var text = String(sentence[r])
            // İyelik eki: "children's" → "children"
            for suffix in ["'s", "’s"] where text.lowercased().hasSuffix(suffix) {
                text.removeLast(2)
                r = r.lowerBound..<sentence.index(r.upperBound, offsetBy: -2)
            }
            guard text.count >= 2, !targets.contains(where: { $0.range.overlaps(r) }) else { continue }
            let allCaps = text.count > 1 && text.allSatisfy { !$0.isLetter || $0.isUppercase }
            let capitalized = text.first?.isUppercase == true
            result.append(Span(range: r, text: text, isProperNounLike: allCaps || (capitalized && !isFirst)))
        }
        return result
    }
}

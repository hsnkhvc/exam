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
}

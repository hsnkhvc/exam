import Foundation

/// Fotoğraftan tanınan metnin kelimelere ayrılması (FR-11, T-01…T-05).
public enum TextProcessing {
    public struct Token: Hashable, Sendable, Identifiable {
        public var text: String
        /// Kısaltma ya da özel ad olabilir ("WHO", "Pfizer"); çeviri zorlanmaz (T-04).
        public var isProperNounLike: Bool
        public var id: String { text }
        public init(text: String, isProperNounLike: Bool) {
            self.text = text
            self.isProperNounLike = isProperNounLike
        }
    }

    /// Satır sonunda tireyle bölünmüş kelimeleri birleştirir ("cardio-" + "vascular" → "cardiovascular") (T-02).
    public static func joinLines(_ lines: [String]) -> String {
        var result = ""
        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            if result.hasSuffix("-"), let last = result.dropLast().last, last.isLetter, line.first?.isLowercase == true {
                result.removeLast()
                result += line
            } else {
                result += result.isEmpty ? line : " " + line
            }
        }
        return result
    }

    private static let turkishLetters = Set("çğıöşüÇĞİÖŞÜ")
    private static let turkishStopwords: Set<String> = ["ve", "bir", "bu", "için", "ile", "da", "de", "olarak", "çok", "daha", "gibi", "ama", "veya", "olan", "her"]
    private static let englishStopwords: Set<String> = ["the", "of", "and", "to", "in", "is", "that", "for", "with", "as", "on", "are", "was", "by", "this", "be", "it", "an", "a"]

    /// Metin büyük olasılıkla İngilizce mi? (T-05: Türkçe metinde false.)
    public static func looksEnglish(_ text: String) -> Bool {
        let words = text.lowercased().split { !$0.isLetter }.map(String.init)
        guard !words.isEmpty else { return false }
        let turkishCharWords = words.filter { $0.contains(where: turkishLetters.contains) }.count
        let trStop = words.filter(turkishStopwords.contains).count
        let enStop = words.filter(englishStopwords.contains).count
        if Double(turkishCharWords) / Double(words.count) > 0.15 { return false }
        if trStop > enStop { return false }
        // İngilizce durak kelimesi yoksa (tek tük kelimeler) yine de ASCII harflerden oluşuyorsa kabul et.
        return words.contains { $0.allSatisfy { $0.isASCII } && $0.count > 1 }
    }

    /// Dokunulabilir kelime listesi: tekrarsız, en az 2 harf, yalnızca Latin harfleri (ve kelime içi tire).
    public static func tokens(from text: String) -> [Token] {
        var seen: Set<String> = []
        var result: [Token] = []
        var sentenceStart = true
        for raw in text.split(whereSeparator: { $0.isWhitespace }) {
            let endsSentence = raw.last.map { ".!?".contains($0) } ?? false
            let trimmed = raw.trimmingCharacters(in: CharacterSet.letters.inverted)
            defer { sentenceStart = endsSentence }
            guard trimmed.count >= 2,
                  trimmed.allSatisfy({ ($0.isLetter && $0.isASCII) || $0 == "-" || $0 == "'" }) else { continue }
            let allCaps = trimmed.allSatisfy { !$0.isLetter || $0.isUppercase }
            let capitalized = trimmed.first?.isUppercase == true
            let properLike = allCaps || (capitalized && !sentenceStart)
            let key = properLike ? trimmed : trimmed.lowercased()
            guard seen.insert(key.lowercased()).inserted else { continue }
            result.append(Token(text: key, isProperNounLike: properLike))
        }
        return result
    }
}

/// Kural tabanlı yedek kök bulucu. Uygulamada önce NaturalLanguage kullanılır; o sonuç vermezse ya da
/// Linux testlerinde bu çalışır. Bilinen kelime listesindeki aday tercih edilir (T-01).
public enum Lemmatizer {
    public static func candidates(for word: String) -> [String] {
        let w = word.lowercased()
        var c: [String] = [w]
        func add(_ s: String) { if s.count >= 2 && !c.contains(s) { c.append(s) } }
        func addVerbStem(_ stem: String) {
            // "stopped" → "stop"; "falling" → "fall"; "increasing" → "increase"; "measured" → "measure".
            if stem.count > 2, let l = stem.last, stem.dropLast().last == l, !"lsfz".contains(l) {
                add(String(stem.dropLast()))
            }
            if needsSilentE(stem) {
                add(stem + "e"); add(stem)
            } else {
                add(stem); add(stem + "e")
            }
        }
        if w.hasSuffix("ies") { add(String(w.dropLast(3)) + "y") }
        if w.hasSuffix("es") { add(String(w.dropLast(2))) }
        if w.hasSuffix("s") && !w.hasSuffix("ss") { add(String(w.dropLast())) }
        if w.hasSuffix("ied") { add(String(w.dropLast(3)) + "y") }
        if w.hasSuffix("ed") {
            addVerbStem(String(w.dropLast(2)))
        }
        if w.hasSuffix("ing") {
            addVerbStem(String(w.dropLast(3)))
        }
        return c
    }

    /// "increas", "measur", "indicat" gibi gövdeler sessiz e ile biter; "develop", "appear", "treat" bitmez.
    static func needsSilentE(_ stem: String) -> Bool {
        let chars = Array(stem)
        guard chars.count >= 3, let last = chars.last else { return false }
        let vowels = Set("aeiou")
        let prev = chars[chars.count - 2]
        let prev2 = chars[chars.count - 3]
        if "csvzgu".contains(last) { return !(last == "s" && prev == "s") }
        if "rt".contains(last) && "aiu".contains(prev) && !vowels.contains(prev2) {
            return !(last == "t" && prev == "i")
        }
        return false
    }

    public static func lemma(for word: String, known: Set<String>) -> String {
        let cands = candidates(for: word)
        if let hit = cands.first(where: known.contains) { return hit }
        let w = word.lowercased()
        // Bilinmiyorsa en olası kural.
        if w.hasSuffix("ies"), w.count > 4 { return String(w.dropLast(3)) + "y" }
        if w.hasSuffix("ing"), w.count > 5 { return cands.count > 1 ? cands[1] : w }
        if w.hasSuffix("ed"), w.count > 4 { return cands.count > 1 ? cands[1] : w }
        if w.hasSuffix("s"), !w.hasSuffix("ss"), !w.hasSuffix("us"), !w.hasSuffix("is"), w.count > 3 { return String(w.dropLast()) }
        return w
    }
}

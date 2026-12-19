import Foundation
import NaturalLanguage
import UIKit
import Vision
import VocabCore

/// Fotoğraftaki metni cihazda tanır (Vision) ve kelimeleri köküne indirir (NaturalLanguage) (FR-11).
enum TextRecognizer {
    enum Outcome {
        case words([TextProcessing.Token])
        case nothingRecognized   // T-03
        case notEnglish          // T-05
    }

    /// Büyük fotoğraflar 3 saniye sınırını aşmasın diye küçültülür.
    static let maxDimension: CGFloat = 2200

    static func recognize(_ image: UIImage) async -> Outcome {
        let prepared = downscaled(image)
        guard let cgImage = prepared.cgImage else { return .nothingRecognized }
        let orientation = CGImagePropertyOrientation(prepared.imageOrientation)
        let lines: [String] = await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["en-US"]
            request.usesLanguageCorrection = true
            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
            do {
                try handler.perform([request])
            } catch {
                return []
            }
            return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        }.value

        let text = TextProcessing.joinLines(lines)
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .nothingRecognized }
        guard isEnglish(text) else { return .notEnglish }
        let tokens = TextProcessing.tokens(from: text)
        return tokens.isEmpty ? .nothingRecognized : .words(tokens)
    }

    static func isEnglish(_ text: String) -> Bool {
        if let language = NLLanguageRecognizer.dominantLanguage(for: text), language == .turkish { return false }
        return TextProcessing.looksEnglish(text)
    }

    /// Önce NaturalLanguage'in kökü; listemizdeki bir kelimeye denk gelmiyorsa kural tabanlı yedek.
    static func lemma(for word: String, known: Set<String>) -> String {
        let lower = word.lowercased()
        let tagger = NLTagger(tagSchemes: [.lemma])
        tagger.string = lower
        let (tag, _) = tagger.tag(at: lower.startIndex, unit: .word, scheme: .lemma)
        if let nl = tag?.rawValue.lowercased(), !nl.isEmpty {
            if known.contains(nl) { return nl }
            let fallback = Lemmatizer.lemma(for: lower, known: known)
            return known.contains(fallback) ? fallback : nl
        }
        return Lemmatizer.lemma(for: lower, known: known)
    }

    private static func downscaled(_ image: UIImage) -> UIImage {
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > maxDimension else { return image }
        let scale = maxDimension / longest
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }
}

extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}

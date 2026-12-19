import SwiftUI
import VocabCore

/// Okuma ekranı: hedef kelimeler işaretli; kelimeye dokununca alt panel, cümleye uzun basınca
/// Türkçe çevirisi (FR-04, T-20).
struct ReadingView: View {
    @Environment(AppModel.self) private var model
    let paragraph: Paragraph
    var highlightWordID: String? = nil
    var fromPlan: Bool = false

    @State private var peekWord: Word?
    @State private var pinnedTranslations: Set<Int> = []

    static let wordScheme = "akademikkelime-word"

    var body: some View {
        if model.isLocked(paragraph) {
            LockedContentView()
        } else {
            content
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(paragraph.label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(paragraph.title)
                    .font(.title2.bold())
                Text("Kelimeye dokun: anlamı. Cümleye uzun bas: Türkçesi.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(paragraph.sentences.enumerated()), id: \.offset) { index, sentence in
                        sentenceView(index: index, sentence: sentence)
                    }
                }
                targetWordList
                NavigationLink {
                    ComprehensionView(paragraph: paragraph)
                } label: {
                    Label("Anlama sorularına geç", systemImage: "questionmark.circle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.top, 8)
            }
            .padding()
            .readableWidth()
        }
        .environment(\.openURL, OpenURLAction { url in
            if url.scheme == Self.wordScheme, let id = url.host, let word = model.content.wordsByID[id] {
                peekWord = word
                return .handled
            }
            return .systemAction
        })
        .sheet(item: $peekWord) { word in
            NavigationStack {
                WordPeekView(word: word)
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button {
                        Speaker.shared.speak(paragraph.englishText)
                    } label: {
                        Label("Paragrafı seslendir", systemImage: "speaker.wave.2")
                    }
                    Button {
                        if pinnedTranslations.count == paragraph.sentences.count {
                            pinnedTranslations = []
                        } else {
                            pinnedTranslations = Set(paragraph.sentences.indices)
                        }
                    } label: {
                        Label("Bütün çevirileri göster/gizle", systemImage: "character.book.closed")
                    }
                    ReportButton(kind: .paragraph, contentID: paragraph.id)
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Paragraftaki hedef kelimeler: metin içi bağlantılara ek olarak VoiceOver ile de kolay erişim.
    private var targetWordList: some View {
        var seen = Set<String>()
        let words = paragraph.targets.compactMap { t -> Word? in
            guard seen.insert(t.wordID).inserted else { return nil }
            return model.content.wordsByID[t.wordID]
        }
        return VStack(alignment: .leading, spacing: 8) {
            Text("Bu paragraftaki kelimeler")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            FlowLayout {
                ForEach(words) { word in
                    Button {
                        peekWord = word
                    } label: {
                        Chip(text: word.word)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("peek-\(word.word)")
                    .accessibilityHint(word.primaryMeaning)
                }
            }
        }
        .padding(.top, 8)
    }

    private func sentenceView(index: Int, sentence: Bilingual) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(attributed(sentence.en))
                .font(.body)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .contextMenu {
                    Button {
                        Speaker.shared.speak(sentence.en)
                    } label: {
                        Label("Cümleyi seslendir", systemImage: "speaker.wave.2")
                    }
                    Button {
                        if pinnedTranslations.contains(index) { pinnedTranslations.remove(index) } else { pinnedTranslations.insert(index) }
                    } label: {
                        Label(pinnedTranslations.contains(index) ? "Çeviriyi gizle" : "Çeviriyi sabitle", systemImage: "pin")
                    }
                } preview: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(sentence.en).font(.subheadline)
                        Divider()
                        Text(sentence.tr).font(.body)
                    }
                    .padding()
                    .frame(width: 320, alignment: .leading)
                }
            if pinnedTranslations.contains(index) {
                Text(sentence.tr)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 8)
                    .overlay(alignment: .leading) { Rectangle().fill(Color.accentColor.opacity(0.4)).frame(width: 2) }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Türkçesi için uzun bas")
    }

    private func attributed(_ text: String) -> AttributedString {
        var result = AttributedString(text)
        for match in Highlighter.matches(in: text, targets: paragraph.targets) {
            let startOffset = text.distance(from: text.startIndex, to: match.range.lowerBound)
            let length = text.distance(from: match.range.lowerBound, to: match.range.upperBound)
            let start = result.index(result.startIndex, offsetByCharacters: startOffset)
            let end = result.index(start, offsetByCharacters: length)
            let range = start..<end
            result[range].link = URL(string: "\(Self.wordScheme)://\(match.wordID)")
            result[range].foregroundColor = .accentColor
            result[range].font = .body.weight(.semibold)
            result[range].underlineStyle = Text.LineStyle(pattern: .solid)
            if match.wordID == highlightWordID {
                result[range].backgroundColor = .yellow.opacity(0.35)
            }
        }
        return result
    }
}

/// Paragrafta kelimeye dokununca açılan alt panel: anlam, tür ve kalıp.
struct WordPeekView: View {
    @Environment(\.dismiss) private var dismiss
    let word: Word

    var body: some View {
        List {
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(word.word).font(.title2.bold())
                        Text(word.partOfSpeechTitle).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    SpeakButton(text: word.word)
                }
                Text(word.meanings.joined(separator: ", ")).font(.title3)
                if let pattern = word.patterns.first {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(pattern.en).font(.headline)
                        Text(pattern.tr).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Kalıp: \(pattern.en), \(pattern.tr)")
                }
                NavigationLink("Kelime kartının tamamı") { WordCardView(word: word) }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Kapat") { dismiss() } }
        }
    }
}

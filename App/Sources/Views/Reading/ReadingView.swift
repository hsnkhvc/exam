import SwiftUI
import VocabCore

/// Okuma ekranı: hedef kelimeler işaretli; kelimeye dokununca alt panel, cümleye uzun basınca
/// Türkçe çevirisi (FR-04, T-20). Hedef dışındaki bir kelimeye dokununca kişisel listeye eklenebilir.
struct ReadingView: View {
    @Environment(AppModel.self) private var model
    let paragraph: Paragraph
    var highlightWordID: String? = nil
    var fromPlan: Bool = false

    @State private var peekWord: Word?
    @State private var addCandidate: TappedWord?
    @State private var pinnedTranslations: Set<Int> = []

    static let wordScheme = "akademikkelime-word"
    static let addScheme = "akademikkelime-add"

    /// Hedef dışı, dokunulan kelime ve geçtiği cümle.
    struct TappedWord: Identifiable {
        let id = UUID()
        let token: TextProcessing.Token
        let sentence: Bilingual
    }

    var body: some View {
        if model.isLocked(paragraph) {
            lockedPreview
        } else {
            content
        }
    }

    /// FR-34: kilitli paragrafın başlığı ve ilk iki cümlesi, ardından paketler.
    private var lockedPreview: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(paragraph.label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(paragraph.title).font(.title2.bold())
                ForEach(Array(paragraph.sentences.prefix(2).enumerated()), id: \.offset) { _, sentence in
                    Text(sentence.en).font(.body).lineSpacing(4)
                }
                Text("…").font(.title3).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .mask(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom))
                LockedContentView(section: paragraph.section)
                    .frame(minHeight: 260)
            }
            .padding()
            .readableWidth()
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(paragraph.label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(paragraph.title)
                    .font(.title2.bold())
                Text("Renkli kelimeye dokun: anlamı. Başka bir kelimeye dokun: listene ekle. Cümleye uzun bas: Türkçesi.")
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
            if url.scheme == Self.addScheme {
                openOtherWord(url)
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
        .sheet(item: $addCandidate) { candidate in
            AddWordSheet(token: candidate.token, sentence: candidate.sentence)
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
            Text(attributed(sentence.en, index: index, personalForms: model.personalWordForms()))
                .tint(.primary)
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
        .accessibilityIdentifier("sentence-\(index)")
    }

    /// Hedef kelimeler renkli, kalın ve altı çizili; öteki kelimeler düz görünür ama dokunulabilir.
    /// Kişisel listeye eklenmiş kelimelerin altı noktalı çizilir.
    private func attributed(_ text: String, index: Int, personalForms: Set<String>) -> AttributedString {
        var result = AttributedString(text)
        func range(_ r: Range<String.Index>) -> Range<AttributedString.Index> {
            let startOffset = text.distance(from: text.startIndex, to: r.lowerBound)
            let length = text.distance(from: r.lowerBound, to: r.upperBound)
            let start = result.index(result.startIndex, offsetByCharacters: startOffset)
            return start..<result.index(start, offsetByCharacters: length)
        }
        let targets = Highlighter.matches(in: text, targets: paragraph.targets)
        for match in targets {
            let r = range(match.range)
            result[r].link = URL(string: "\(Self.wordScheme)://\(match.wordID)")
            result[r].foregroundColor = .accentColor
            result[r].font = .body.weight(.semibold)
            result[r].underlineStyle = Text.LineStyle(pattern: .solid, color: .accentColor)
            result[r].backgroundColor = match.wordID == highlightWordID ? .yellow.opacity(0.35) : .accentColor.opacity(0.10)
        }
        for span in Highlighter.otherWords(in: text, excluding: targets) {
            var components = URLComponents()
            components.scheme = Self.addScheme
            components.host = "word"
            components.queryItems = [URLQueryItem(name: "t", value: span.text),
                                     URLQueryItem(name: "s", value: String(index)),
                                     URLQueryItem(name: "p", value: span.isProperNounLike ? "1" : "0")]
            guard let url = components.url else { continue }
            let r = range(span.range)
            result[r].link = url
            result[r].foregroundColor = .primary
            if personalForms.contains(span.text.lowercased()) {
                result[r].underlineStyle = Text.LineStyle(pattern: .dot, color: .secondary)
            }
        }
        return result
    }

    /// Hedef dışı kelime: listemizde varsa kendi kartımız, yoksa kişisel listeye ekleme penceresi.
    private func openOtherWord(_ url: URL) {
        guard let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let text = items.first(where: { $0.name == "t" })?.value,
              let index = items.first(where: { $0.name == "s" })?.value.flatMap(Int.init),
              paragraph.sentences.indices.contains(index) else { return }
        let properLike = items.first(where: { $0.name == "p" })?.value == "1"
        if !properLike {
            let lemma = TextRecognizer.lemma(for: text, known: model.content.knownLemmas)
            if let word = model.content.word(matching: lemma, preferring: model.activeSection) {
                peekWord = word
                return
            }
        }
        addCandidate = TappedWord(token: TextProcessing.Token(text: properLike ? text : text.lowercased(), isProperNounLike: properLike),
                                  sentence: paragraph.sentences[index])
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

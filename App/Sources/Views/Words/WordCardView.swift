import SwiftUI
import VocabCore

/// Kelime kartı: kelime, tür, anlam, kalıplar, örnek cümle, eş anlamlılar, geçtiği paragraflar,
/// telaffuz (FR-06), favori (FR-09) ve hata bildirimi (FR-19).
struct WordCardView: View {
    @Environment(AppModel.self) private var model
    let word: Word
    /// Yeni kelimeler sayfasında gömülü gösterilirken başlık ve araç çubuğu kullanılmaz.
    var embedded = false

    var body: some View {
        if model.isLocked(word) {
            LockedContentView()
        } else {
            card
        }
    }

    private var card: some View {
        let state = model.state(word.id)
        return List {
            Section {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(word.word).font(.largeTitle.bold())
                        Text("\(word.partOfSpeechTitle) · \(word.band.title)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    SpeakButton(text: word.word).font(.title2)
                    if embedded { favoriteButton.font(.title2).buttonStyle(.borderless) }
                }
                Text(word.meanings.joined(separator: ", ")).font(.title3)
                HStack {
                    Text(state.status.title)
                    if let next = state.nextReview, state.status != .new {
                        Text("· sonraki tekrar \(next.startDate().formatted(date: .abbreviated, time: .omitted))")
                    }
                    if state.isHard { Text("· zor").foregroundStyle(.orange) }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            if !word.patterns.isEmpty {
                Section("Kalıplar") {
                    ForEach(word.patterns, id: \.self) { p in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.en).font(.headline)
                                Text(p.tr).foregroundStyle(.secondary)
                            }
                            Spacer()
                            SpeakButton(text: p.en, label: "Kalıbı seslendir")
                        }
                    }
                }
            }
            Section("Örnek cümle") {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(word.example.en)
                        Text(word.example.tr).foregroundStyle(.secondary)
                    }
                    Spacer()
                    SpeakButton(text: word.example.en, label: "Cümleyi seslendir")
                }
            }
            if !word.synonyms.isEmpty {
                Section("Eş anlamlılar") {
                    FlowLayout {
                        ForEach(word.synonyms, id: \.self) { Chip(text: $0) }
                    }
                    .padding(.vertical, 4)
                }
            }
            let paragraphs = model.content.paragraphs(containing: word.id)
            if !paragraphs.isEmpty {
                Section("Geçtiği paragraflar") {
                    ForEach(paragraphs) { p in
                        NavigationLink {
                            ReadingView(paragraph: p, highlightWordID: word.id)
                        } label: {
                            VStack(alignment: .leading) {
                                Text(p.title)
                                Text(p.label).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            Section {
                ReportButton(kind: .word, contentID: word.id)
            }
        }
        .navigationTitle(embedded ? "" : word.word)
        .toolbar {
            if !embedded {
                ToolbarItem(placement: .primaryAction) {
                    favoriteButton
                }
            }
        }
    }

    private var favoriteButton: some View {
        let favorite = model.isFavorite(word.id)
        return Button {
            model.toggleFavorite(word.id)
        } label: {
            Image(systemName: favorite ? "star.fill" : "star")
        }
        .accessibilityLabel(favorite ? "Favorilerden çıkar" : "Favorilere ekle")
    }
}

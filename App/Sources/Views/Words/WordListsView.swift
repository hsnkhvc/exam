import SwiftUI
import VocabCore

/// Kelime listeleri: tümü, favoriler, zor kelimeler, kişisel kelimeler (FR-09, FR-11).
struct WordListsView: View {
    @Environment(AppModel.self) private var model
    @State private var list = ListKind.all
    @State private var query = ""
    @State private var showPhoto = false

    enum ListKind: String, CaseIterable, Identifiable {
        case all = "Tümü", favorites = "Favoriler", hard = "Zor", personal = "Kişisel"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Liste", selection: $list) {
                        ForEach(ListKind.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                }
                switch list {
                case .all: wordRows(model.content.words(in: model.activeSection))
                case .favorites: progressRows(model.favoriteWordIDs(), emptyText: "Kelime kartındaki yıldızla favori ekleyebilirsin.")
                case .hard: progressRows(model.hardWordIDs(), emptyText: "Tekrarda iki kez Bilmiyorum dediğin ya da bağlam sorusunda yanlış yaptığın kelimeler burada toplanır.")
                case .personal: personalRows
                }
            }
            .searchable(text: $query, prompt: "Kelime ya da anlam ara")
            .navigationTitle(model.activeSection.title)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showPhoto = true
                    } label: {
                        Label("Fotoğraftan ekle", systemImage: "camera.viewfinder")
                    }
                }
                if list != .all {
                    ToolbarItem(placement: .topBarLeading) {
                        NavigationLink {
                            ListStudyView(title: list.rawValue, items: studyItems)
                        } label: {
                            Label("Çalış", systemImage: "rectangle.stack")
                        }
                        .disabled(studyItems.isEmpty)
                    }
                }
            }
            .sheet(isPresented: $showPhoto) {
                PhotoWordView()
            }
        }
    }

    private func matches(_ text: String, _ meaning: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return q.isEmpty || text.lowercased().contains(q) || meaning.lowercased().contains(q)
    }

    @ViewBuilder
    private func wordRows(_ words: [Word]) -> some View {
        let filtered = words.filter { matches($0.word, $0.meanings.joined(separator: " ")) }
        Section {
            ForEach(filtered) { word in
                NavigationLink {
                    WordCardView(word: word)
                } label: {
                    WordRow(word: word, state: model.state(word.id), locked: model.isLocked(word))
                }
            }
        } footer: {
            if !model.hasPremium {
                Text("Ücretsiz kullanımda her bölümün ilk 100 kelimesi açıktır.")
            }
        }
    }

    @ViewBuilder
    private func progressRows(_ ids: [String], emptyText: String) -> some View {
        let words = ids.compactMap { model.content.wordsByID[$0] }.sorted { $0.word < $1.word }
        let personal = model.personalWords().filter { ids.contains($0.progressID) }
        if words.isEmpty && personal.isEmpty {
            Text(emptyText).foregroundStyle(.secondary)
        } else {
            wordRows(words)
            if !personal.isEmpty {
                Section("Kişisel") {
                    ForEach(personal) { PersonalRow(word: $0) }
                }
            }
        }
    }

    @ViewBuilder
    private var personalRows: some View {
        let words = model.personalWords().filter { matches($0.lemma, $0.meaning) }
        if words.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Henüz kişisel kelimen yok.")
                Text("Paragraf okurken bilmediğin kelimeye dokun ya da kitaptan bir sayfanın fotoğrafını çek; kelime listene ve tekrara girsin.")
                    .foregroundStyle(.secondary)
                Button("Fotoğraftan ekle") { showPhoto = true }
            }
        } else {
            Section {
                ForEach(words) { PersonalRow(word: $0) }
                    .onDelete { offsets in
                        for i in offsets { model.delete(words[i]) }
                    }
            }
        }
    }

    private var studyItems: [ReviewItem] {
        switch list {
        case .all: return []
        case .favorites: return model.favoriteWordIDs().compactMap(model.reviewItem(for:))
        case .hard: return model.hardWordIDs().compactMap(model.reviewItem(for:))
        case .personal: return model.personalWords().compactMap { model.reviewItem(for: $0.progressID) }
        }
    }
}

struct WordRow: View {
    let word: Word
    let state: SRSState
    let locked: Bool

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(word.word).font(.headline)
                Text(word.primaryMeaning).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            if locked {
                Image(systemName: "lock.fill").foregroundStyle(.secondary).accessibilityLabel("kilitli")
            } else if state.status != .new {
                Text(state.status.title)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(color.opacity(0.15)))
                    .foregroundStyle(color)
            }
        }
    }

    private var color: Color {
        switch state.status {
        case .learned: return .green
        case .familiar: return .blue
        case .learning: return .orange
        case .new: return .secondary
        }
    }
}

struct PersonalRow: View {
    @Environment(AppModel.self) private var model
    let word: PersonalWord

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(word.lemma).font(.headline)
                Text(word.meaning.isEmpty ? "anlam girilmedi" : word.meaning)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            SpeakButton(text: word.lemma)
            Text(model.state(word.progressID).status.title).font(.caption).foregroundStyle(.secondary)
        }
    }
}

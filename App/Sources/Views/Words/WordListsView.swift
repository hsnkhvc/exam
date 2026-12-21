import SwiftUI
import VocabCore

/// Kelime listeleri: tümü, favoriler, zor kelimeler, kişisel kelimeler ve yanlış yanıtlanan sorular
/// (FR-09, FR-11, FR-24).
struct WordListsView: View {
    @Environment(AppModel.self) private var model
    @State private var list = ListKind.all
    @State private var query = ""
    @State private var showPhoto = false

    enum ListKind: String, CaseIterable, Identifiable {
        case all = "Tümü", favorites = "Favoriler", hard = "Zor", personal = "Kişisel", mistakes = "Yanlış"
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
                case .mistakes: mistakeRows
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
                if list == .mistakes {
                    ToolbarItem(placement: .topBarLeading) {
                        NavigationLink {
                            PracticeSessionView(title: "Yanlışlarım", emptyText: "Yanlış yaptığın soru kalmadı.") {
                                model.mistakes().compactMap(model.exercise(for:))
                            }
                        } label: {
                            Label("Çalış", systemImage: "arrow.counterclockwise")
                        }
                        .disabled(model.mistakes().isEmpty)
                    }
                } else if list != .all {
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

    @ViewBuilder
    private var mistakeRows: some View {
        let records = model.mistakes()
        let items = records.compactMap { r in model.exercise(for: r).map { (r, $0) } }
            .filter { matches($0.1.prompt, $0.1.options[$0.1.answerIndex]) }
        if items.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Yanlış yaptığın soru yok.")
                Text("Anlama, alıştırma, çeviri, bağlaç ve edat sorularında yanlış yaptıkların burada toplanır. Bir soruyu üst üste iki kez doğru yanıtlayınca listeden çıkar.")
                    .foregroundStyle(.secondary)
            }
        } else {
            Section {
                ForEach(items, id: \.0.questionID) { item in
                    NavigationLink {
                        MistakeDetailView(mistake: item.0, exercise: item.1)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.1.kind.title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            Text(item.1.prompt).lineLimit(2)
                            if item.1.options.indices.contains(item.0.lastWrongChoice) {
                                Text("Senin yanıtın: \(item.1.options[item.0.lastWrongChoice])")
                                    .font(.subheadline)
                                    .foregroundStyle(.red)
                                    .lineLimit(1)
                            }
                            Text("Doğrusu: \(item.1.options[item.1.answerIndex])")
                                .font(.subheadline)
                                .foregroundStyle(.green)
                                .lineLimit(1)
                            Text("\(item.0.wrongCount) kez yanlış" + (item.0.correctStreak > 0 ? " · 1 doğru, bir doğru daha" : ""))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { offsets in
                    for i in offsets { model.delete(items[i].0) }
                }
            } footer: {
                Text("Soruya dokununca senin yanıtını, doğrusunu ve açıklamasını görürsün. Üst üste iki doğru yanıtta soru listeden çıkar.")
            }
        }
    }

    private var studyItems: [ReviewItem] {
        switch list {
        case .all, .mistakes: return []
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

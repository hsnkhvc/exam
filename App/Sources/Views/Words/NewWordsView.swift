import SwiftUI
import VocabCore

/// Günün yeni kelimeleri: kart kart incelenir, "Öğrendim" ile tekrara girer.
struct NewWordsView: View {
    @Environment(AppModel.self) private var model
    @State private var selection = 0

    var body: some View {
        let ids = model.planRecord?.plan.newWordIDs ?? []
        let learned = model.planRecord?.progress.learnedNewWordIDs ?? []
        let words = ids.compactMap { model.content.wordsByID[$0] }
        Group {
            if words.isEmpty {
                // Plan boşsa Bugün ekranı buraya bağlantı vermez; bu görünüm yalnızca gün dönümünde açık kalırsa çıkar.
                ContentUnavailableView("Bugün yeni kelime yok", systemImage: "checkmark.circle",
                                       description: Text("Tekrar ve paragrafla devam et."))
            } else {
                VStack(spacing: 0) {
                    TabView(selection: $selection) {
                        ForEach(Array(words.enumerated()), id: \.element.id) { i, word in
                            WordCardView(word: word, embedded: true)
                                .tag(i)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    if words.indices.contains(selection) {
                        let word = words[selection]
                        let isLearned = learned.contains(word.id)
                        HStack {
                            Text("\(selection + 1)/\(words.count)").foregroundStyle(.secondary)
                            Spacer()
                            Button {
                                model.learnNewWord(word)
                                if selection + 1 < words.count { withAnimation { selection += 1 } }
                            } label: {
                                Label(isLearned ? "Tekrara eklendi" : "Öğrendim, tekrara ekle",
                                      systemImage: isLearned ? "checkmark" : "plus")
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(isLearned)
                        }
                        .padding()
                        .background(.bar)
                    }
                }
            }
        }
        .navigationTitle("Yeni kelimeler")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if let first = words.firstIndex(where: { !learned.contains($0.id) }) { selection = first }
        }
    }
}

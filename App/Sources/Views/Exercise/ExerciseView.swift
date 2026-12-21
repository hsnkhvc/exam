import SwiftUI
import VocabCore

/// Günlük 5 alıştırma sorusu: kelime, çeviri ve bağlaç ya da edat soruları (FR-08, FR-20–22).
struct ExerciseView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var exercises: [Exercise] = []
    @State private var index = 0
    @State private var selected: Int?
    @State private var correctCount = 0
    @State private var loaded = false

    var body: some View {
        Group {
            if !loaded {
                ProgressView()
            } else if exercises.isEmpty {
                ContentUnavailableView("Bugün alıştırma yok", systemImage: "checkmark.circle")
            } else if index >= exercises.count {
                SessionSummary(correct: correctCount, total: exercises.count, buttonTitle: "Bugün ekranına dön") { dismiss() }
            } else {
                ScrollView {
                    ExerciseCard(exercise: exercises[index], position: "\(index + 1)/\(exercises.count)",
                                 progress: Double(index) / Double(exercises.count),
                                 nextTitle: index + 1 < exercises.count ? "Sonraki" : "Bitir", selected: selected) { i in
                        selected = i
                        let ex = exercises[index]
                        if i == ex.answerIndex { correctCount += 1 }
                        model.recordExerciseAnswered()
                        model.recordAnswer(questionID: ex.id, correct: i == ex.answerIndex, kind: ex.kind, exercise: ex, chosen: i)
                    } next: {
                        index += 1
                        selected = nil
                    }
                }
            }
        }
        .navigationTitle("Alıştırma")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !loaded else { return }
            exercises = model.todayExercises()
            // Daha önce çözülenleri atla.
            index = min(model.planRecord?.progress.exercisesDone ?? 0, exercises.count)
            loaded = true
        }
    }
}

/// Ek alıştırma ya da yanlışlarım oturumu. Günlük plana sayılmaz.
struct PracticeSessionView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let title: String
    let emptyText: String
    let load: () -> [Exercise]

    @State private var exercises: [Exercise] = []
    @State private var index = 0
    @State private var selected: Int?
    @State private var correctCount = 0
    @State private var loaded = false

    var body: some View {
        Group {
            if !loaded {
                ProgressView()
            } else if exercises.isEmpty {
                ContentUnavailableView("Soru yok", systemImage: "tray", description: Text(emptyText))
            } else if index >= exercises.count {
                SessionSummary(correct: correctCount, total: exercises.count, buttonTitle: "Yeni sorularla devam et") {
                    restart()
                }
            } else {
                ScrollView {
                    ExerciseCard(exercise: exercises[index], position: "\(index + 1)/\(exercises.count)",
                                 progress: Double(index) / Double(exercises.count),
                                 nextTitle: index + 1 < exercises.count ? "Sonraki" : "Bitir", selected: selected) { i in
                        selected = i
                        let ex = exercises[index]
                        if i == ex.answerIndex { correctCount += 1 }
                        model.recordAnswer(questionID: ex.id, correct: i == ex.answerIndex, kind: ex.kind, exercise: ex, chosen: i)
                    } next: {
                        index += 1
                        selected = nil
                    }
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !loaded else { return }
            restart()
        }
    }

    private func restart() {
        exercises = load()
        index = 0
        selected = nil
        correctCount = 0
        loaded = true
    }
}

struct SessionSummary: View {
    let correct: Int
    let total: Int
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.seal.fill").font(.system(size: 60)).foregroundStyle(.green)
            Text("\(correct)/\(total) doğru").font(.title.bold())
            if correct < total {
                Text("Yanlış yaptıkların Kelimeler sekmesindeki Yanlış listesine eklendi.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Spacer()
            Button(buttonTitle, action: action).buttonStyle(.borderedProminent)
        }
        .padding()
    }
}

/// Tek bir çoktan seçmeli soru ve yanıttan sonraki açıklama.
struct ExerciseCard: View {
    @Environment(AppModel.self) private var model
    let exercise: Exercise
    let position: String
    let progress: Double
    let nextTitle: String
    let selected: Int?
    let onSelect: (Int) -> Void
    let next: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ProgressView(value: progress)
            Text("\(position) · \(exercise.kind.title)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(exercise.prompt).font(.title3.bold())
            if let hint = exercise.hint {
                Text(hint).font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(Array(exercise.options.enumerated()), id: \.offset) { i, option in
                OptionButton(letter: OptionButton.letter(i), text: option,
                             state: OptionButton.state(index: i, selected: selected, correct: exercise.answerIndex)) {
                    guard selected == nil else { return }
                    onSelect(i)
                }
            }
            if selected != nil {
                feedback
                if !nextTitle.isEmpty {
                    Button(nextTitle, action: next)
                        .buttonStyle(.borderedProminent)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding()
        .readableWidth()
    }

    @ViewBuilder
    private var feedback: some View {
        let word = exercise.kind == .fillBlank || exercise.kind == .synonym ? model.content.wordsByID[exercise.wordID] : nil
        VStack(alignment: .leading, spacing: 8) {
            if let word {
                HStack {
                    Text("\(word.word): \(word.meanings.joined(separator: ", "))")
                    Spacer()
                    ReportButton(kind: .word, contentID: word.id).labelStyle(.iconOnly)
                }
            }
            if let explanation = exercise.explanation {
                Text(explanation)
            }
            if let pid = exercise.paragraphID, let paragraph = model.content.paragraphsByID[pid] {
                NavigationLink {
                    ReadingView(paragraph: paragraph)
                } label: {
                    Label(exercise.kind == .comprehension ? "Paragrafı aç" : "Cümlenin geçtiği paragrafı aç",
                          systemImage: "doc.text")
                }
            }
        }
        .font(.callout)
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.tertiarySystemBackground)))
    }
}

/// Yanlışlar listesinden açılan soru: verilen yanıt kırmızı, doğrusu yeşil, açıklama ve paragraf bağlantısı (FR-24).
struct MistakeDetailView: View {
    let mistake: MistakeRecord
    let exercise: Exercise

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if !hasChoice {
                    Text("Bu soruda hangi şıkkı seçtiğin kaydedilmemiş; doğru yanıt yeşil gösteriliyor.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal)
                        .padding(.top)
                        .readableWidth()
                }
                ExerciseCard(exercise: exercise, position: "\(mistake.wrongCount) kez yanlış", progress: 1,
                             nextTitle: "", selected: hasChoice ? mistake.lastWrongChoice : exercise.answerIndex,
                             onSelect: { _ in }, next: {})
            }
        }
        .navigationTitle(exercise.kind.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var hasChoice: Bool {
        exercise.options.indices.contains(mistake.lastWrongChoice)
    }
}

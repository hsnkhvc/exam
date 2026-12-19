import SwiftUI
import VocabCore

/// Günlük 5 alıştırma sorusu: boşluk doldurma ve eş anlam (FR-08).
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
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 60)).foregroundStyle(.green)
                    Text("\(correctCount)/\(exercises.count) doğru").font(.title.bold())
                    Spacer()
                    Button("Bugün ekranına dön") { dismiss() }.buttonStyle(.borderedProminent)
                }
                .padding()
            } else {
                exerciseView(exercises[index])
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

    private func exerciseView(_ ex: Exercise) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ProgressView(value: Double(index), total: Double(exercises.count))
                Text("\(index + 1)/\(exercises.count) · \(ex.kind.title)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(ex.prompt).font(.title3.bold())
                if let hint = ex.hint {
                    Text(hint).font(.footnote).foregroundStyle(.secondary)
                }
                ForEach(Array(ex.options.enumerated()), id: \.offset) { i, option in
                    OptionButton(letter: OptionButton.letter(i), text: option,
                                 state: OptionButton.state(index: i, selected: selected, correct: ex.answerIndex)) {
                        guard selected == nil else { return }
                        selected = i
                        if i == ex.answerIndex { correctCount += 1 }
                        model.recordExerciseAnswered()
                    }
                }
                if selected != nil {
                    if let word = model.content.wordsByID[ex.wordID] {
                        HStack {
                            Text("\(word.word): \(word.meanings.joined(separator: ", "))")
                            Spacer()
                            ReportButton(kind: .word, contentID: word.id).labelStyle(.iconOnly)
                        }
                        .font(.callout)
                        .padding()
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.tertiarySystemBackground)))
                    }
                    Button(index + 1 < exercises.count ? "Sonraki" : "Bitir") {
                        index += 1
                        selected = nil
                    }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding()
            .readableWidth()
        }
    }
}

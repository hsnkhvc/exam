import SwiftUI
import VocabCore

/// 20 soruluk seviye belirleme testi (FR-02).
struct LevelTestView: View {
    @Environment(AppModel.self) private var model
    let section: ExamSection
    let onFinish: (LevelResult) -> Void

    @State private var questions: [Question] = []
    @State private var index = 0
    @State private var answers: [String: Int] = [:]
    @State private var result: LevelResult?

    var body: some View {
        Group {
            if let result {
                resultView(result)
            } else if questions.isEmpty {
                ProgressView()
            } else {
                questionView(questions[index])
            }
        }
        .navigationTitle("Seviye testi")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if questions.isEmpty { questions = model.levelTestQuestions(section) }
        }
    }

    private func questionView(_ q: Question) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ProgressView(value: Double(index), total: Double(questions.count))
                Text("Soru \(index + 1) / \(questions.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(q.text).font(.title3.bold())
                ForEach(Array(q.options.enumerated()), id: \.offset) { i, option in
                    OptionButton(letter: OptionButton.letter(i), text: option, state: answers[q.id] == i ? .selectedCorrect : .idle) {
                        answers[q.id] = i
                        advance()
                    }
                }
                Button("Bilmiyorum") {
                    answers[q.id] = -1
                    advance()
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
            }
            .padding()
            .readableWidth()
        }
    }

    private func advance() {
        if index + 1 < questions.count {
            index += 1
        } else {
            result = LevelTest.evaluate(questions: questions, answers: answers, wordsByID: model.content.wordsByID)
        }
    }

    private func resultView(_ r: LevelResult) -> some View {
        List {
            Section {
                VStack(spacing: 8) {
                    Text("Seviyen").foregroundStyle(.secondary)
                    Text(r.level.title).font(.largeTitle.bold())
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical)
            }
            Section("Bantlara göre") {
                ForEach(Band.allCases, id: \.self) { band in
                    HStack {
                        Text(band.title)
                        Spacer()
                        Text(Formatting.percent(r.scores[band] ?? 0))
                        if r.familiarBands.contains(band) {
                            Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
                                .accessibilityLabel("tanıdık")
                        }
                    }
                }
            }
            Section {
                Text(r.familiarBands.isEmpty
                     ? "Plan temel kelimelerden başlayacak."
                     : "%70 ve üstü doğru yaptığın bantların kelimeleri “tanıdık” işaretlendi ve uzun aralıkla tekrara girecek.")
                Button("Devam") { onFinish(r) }
                    .frame(maxWidth: .infinity)
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}

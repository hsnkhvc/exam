import SwiftUI
import VocabCore

/// Okuduğunu anlama soruları: ana fikir, çıkarım, bağlamda anlam (FR-05).
struct ComprehensionView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let paragraph: Paragraph

    @State private var index = 0
    @State private var answers: [String: Int] = [:]
    @State private var finished = false

    private var questions: [Question] { model.content.questions(for: paragraph) }

    var body: some View {
        Group {
            if finished {
                summary
            } else if questions.indices.contains(index) {
                questionView(questions[index])
            } else {
                ContentUnavailableView("Soru yok", systemImage: "questionmark")
            }
        }
        .navigationTitle("Anlama soruları")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func questionView(_ q: Question) -> some View {
        let selected = answers[q.id]
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("\(index + 1)/\(questions.count) · \(q.kind.title)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    ReportButton(kind: .question, contentID: q.id).labelStyle(.iconOnly)
                }
                Text(q.text).font(.title3.bold())
                ForEach(Array(q.options.enumerated()), id: \.offset) { i, option in
                    OptionButton(letter: OptionButton.letter(i), text: option,
                                 state: OptionButton.state(index: i, selected: selected, correct: q.answerIndex)) {
                        guard selected == nil else { return }
                        answers[q.id] = i
                        model.recordAnswer(questionID: q.id, correct: i == q.answerIndex, kind: .comprehension,
                                           section: paragraph.section, chosen: i)
                        // Bağlam sorusunu yanlış yapılan kelime zor kelimelere eklenir.
                        if q.kind == .context, i != q.answerIndex, let wid = q.wordID {
                            model.markHard(wid)
                        }
                    }
                }
                if let selected {
                    VStack(alignment: .leading, spacing: 6) {
                        Label(selected == q.answerIndex ? "Doğru" : "Doğru cevap: \(OptionButton.letter(q.answerIndex))",
                              systemImage: selected == q.answerIndex ? "checkmark.circle.fill" : "info.circle")
                            .font(.headline)
                            .foregroundStyle(selected == q.answerIndex ? .green : .orange)
                        Text(q.explanation)
                        if q.kind == .context, selected != q.answerIndex {
                            Text("Bu kelime zor kelimeler listene eklendi.").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(.tertiarySystemBackground)))
                    Button(index + 1 < questions.count ? "Sonraki soru" : "Bitir") {
                        if index + 1 < questions.count {
                            index += 1
                        } else {
                            model.completeParagraph(paragraph, answers: answers)
                            finished = true
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding()
            .readableWidth()
        }
    }

    private var summary: some View {
        let correct = questions.filter { answers[$0.id] == $0.answerIndex }.count
        return VStack(spacing: 16) {
            Spacer()
            Image(systemName: correct == questions.count ? "star.circle.fill" : "checkmark.circle")
                .font(.system(size: 60))
                .foregroundStyle(.tint)
            Text("\(correct)/\(questions.count) doğru").font(.title.bold())
            Text("Paragraf tamamlandı.").foregroundStyle(.secondary)
            Spacer()
            Button("Bugün ekranına dön") { dismiss() }
                .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}

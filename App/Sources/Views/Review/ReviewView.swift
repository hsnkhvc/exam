import SwiftUI
import VocabCore

/// Aralıklı tekrar oturumu (FR-07). Ön yüz: kelime ve bir kalıp; arka yüz: anlam.
/// Bilmiyorum denen kart aynı oturumda yeniden gösterilir.
struct ReviewView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var queue: [ReviewItem] = []
    @State private var relearning: Set<String> = []
    @State private var graded: Set<String> = []
    @State private var revealed = false
    @State private var loaded = false
    @State private var hardNotice: String?

    var body: some View {
        Group {
            if !loaded {
                ProgressView()
            } else if let item = queue.first {
                cardView(item)
            } else {
                ContentUnavailableView {
                    Label(graded.isEmpty ? "Bekleyen tekrar yok" : "Tekrar bitti", systemImage: "checkmark.seal")
                } description: {
                    Text(graded.isEmpty ? "Yeni öğrendiğin kelimeler yarın tekrara gelir." : "\(graded.count) kart tekrar edildi.")
                } actions: {
                    Button("Bugün ekranına dön") { dismiss() }
                }
            }
        }
        .navigationTitle("Tekrar")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !loaded else { return }
            queue = model.dueReviewItems()
            loaded = true
        }
    }

    private func cardView(_ item: ReviewItem) -> some View {
        VStack(spacing: 16) {
            HStack {
                Text("Kalan \(queue.count)").foregroundStyle(.secondary)
                Spacer()
                if relearning.contains(item.id) {
                    Text("Yeniden").font(.caption).padding(4).background(Capsule().fill(.orange.opacity(0.2)))
                }
            }
            .font(.subheadline)
            Spacer(minLength: 0)
            VStack(spacing: 12) {
                HStack {
                    Text(item.front).font(.largeTitle.bold())
                    SpeakButton(text: item.front).font(.title2)
                }
                if let pattern = item.pattern {
                    Text(pattern).font(.title3).foregroundStyle(.secondary)
                }
                if revealed {
                    Divider().padding(.vertical, 8)
                    Text(item.meaning).font(.title2).multilineTextAlignment(.center)
                    if let tr = item.patternTranslation { Text(tr).foregroundStyle(.secondary) }
                    if let example = item.example {
                        VStack(spacing: 4) {
                            Text(example.en).italic()
                            if !example.tr.isEmpty {
                                Text(example.tr).font(.callout).foregroundStyle(.secondary)
                            }
                        }
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(24)
            .background(RoundedRectangle(cornerRadius: 20).fill(Color(.secondarySystemBackground)))
            .onTapGesture { withAnimation { revealed = true } }
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(revealed ? "" : "Anlamı göstermek için dokun")
            if let hardNotice {
                Text(hardNotice).font(.footnote).foregroundStyle(.orange)
            }
            Spacer(minLength: 0)
            if revealed {
                HStack(spacing: 10) {
                    gradeButton(.again, color: .red, item: item)
                    gradeButton(.hard, color: .orange, item: item)
                    gradeButton(.good, color: .green, item: item)
                }
            } else {
                Button {
                    withAnimation { revealed = true }
                } label: {
                    Text("Anlamı göster").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
        .padding()
    }

    private func gradeButton(_ grade: ReviewGrade, color: Color, item: ReviewItem) -> some View {
        Button {
            apply(grade, to: item)
        } label: {
            Text(grade.title).frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(color)
        .controlSize(.large)
    }

    private func apply(_ grade: ReviewGrade, to item: ReviewItem) {
        let firstTime = !graded.contains(item.id)
        let outcome = model.grade(item, grade: grade, relearning: relearning.contains(item.id), countsTowardPlan: firstTime)
        graded.insert(item.id)
        hardNotice = outcome.becameHard ? "“\(item.front)” zor kelimelere eklendi." : nil
        queue.removeFirst()
        if outcome.repeatInSession {
            relearning.insert(item.id)
            queue.append(item)
        } else {
            relearning.remove(item.id)
        }
        revealed = false
    }
}

/// Favori, zor ya da kişisel listeyi ayrı çalışma (FR-09). Tekrar takvimini değiştirmez.
struct ListStudyView: View {
    let title: String
    let items: [ReviewItem]

    @State private var index = 0
    @State private var revealed = false

    var body: some View {
        VStack(spacing: 16) {
            if items.isEmpty {
                ContentUnavailableView("Liste boş", systemImage: "tray")
            } else {
                let item = items[index]
                Text("\(index + 1)/\(items.count)").foregroundStyle(.secondary)
                Spacer()
                VStack(spacing: 12) {
                    HStack {
                        Text(item.front).font(.largeTitle.bold())
                        SpeakButton(text: item.front)
                    }
                    if let p = item.pattern { Text(p).foregroundStyle(.secondary) }
                    if revealed {
                        Divider()
                        Text(item.meaning).font(.title2).multilineTextAlignment(.center)
                        if let tr = item.patternTranslation { Text(tr).foregroundStyle(.secondary) }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(24)
                .background(RoundedRectangle(cornerRadius: 20).fill(Color(.secondarySystemBackground)))
                .onTapGesture { withAnimation { revealed.toggle() } }
                Spacer()
                HStack {
                    Button("Önceki") { move(-1) }.disabled(index == 0)
                    Spacer()
                    Button(revealed ? "Gizle" : "Anlamı göster") { withAnimation { revealed.toggle() } }
                    Spacer()
                    Button("Sonraki") { move(1) }.disabled(index + 1 >= items.count)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func move(_ delta: Int) {
        index = max(0, min(items.count - 1, index + delta))
        revealed = false
    }
}

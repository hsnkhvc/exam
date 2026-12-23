import SwiftUI
import VocabCore

/// İlerleme ve istatistik (FR-16).
struct StatsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            List {
                let stats = model.statistics(model.activeSection)
                Section(model.activeSection.title) {
                    StatRow(title: "Öğrenilen kelime", value: "\(stats.learnedWords)",
                            detail: "Tekrar aralığı 7 gün ve üstü olanlar")
                    StatRow(title: "Seri", value: "\(model.streak) gün", detail: "Planı art arda tamamladığın günler")
                    VStack(alignment: .leading, spacing: 6) {
                        StatRow(title: "Bölüm ilerlemesi", value: Formatting.percent(stats.progressRatio),
                                detail: "\(stats.learnedWords) öğrenildi · \(stats.familiarWords) tanıdık · \(stats.inProgressWords) öğreniliyor · toplam \(stats.totalWords)")
                        ProgressView(value: stats.progressRatio)
                    }
                    StatRow(title: "Anlama sorularında başarı",
                            value: stats.comprehensionAccuracy.map(Formatting.percent) ?? "—",
                            detail: "\(stats.correctComprehension)/\(stats.answeredComprehension) doğru")
                    StatRow(title: "Bekleyen tekrar", value: "\(model.pendingReviewCount)", detail: nil)
                }
                let attempts = model.finishedAttempts(in: model.activeSection)
                if !attempts.isEmpty {
                    Section("Deneme sonuçları") {
                        ForEach(attempts, id: \.attempt.id) { exam, attempt in
                            NavigationLink {
                                MockResultView(exam: exam, attempt: attempt)
                            } label: {
                                StatRow(title: exam.title, value: "\(MockClock.points(attempt.correctCount)) puan",
                                        detail: "\(attempt.correctCount)/\(exam.questions.count) doğru · \((attempt.finishedAt ?? attempt.startedAt).formatted(date: .abbreviated, time: .omitted))")
                            }
                        }
                    }
                }
                Section("Bütün bölümler") {
                    ForEach(ExamSection.allCases) { section in
                        let s = model.statistics(section)
                        HStack {
                            Text(section.title)
                            Spacer()
                            Text("\(s.learnedWords) öğrenildi · \(Formatting.percent(s.progressRatio))")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("İlerleme")
        }
    }
}

struct StatRow: View {
    let title: String
    let value: String
    let detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                Text(value).font(.title3.bold()).monospacedDigit()
            }
            if let detail {
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

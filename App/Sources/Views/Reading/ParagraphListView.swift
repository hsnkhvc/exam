import SwiftUI
import VocabCore

/// Bölümdeki bütün paragraflar (FR-34). Kilitli paragraflar başlık, kelime sayısı ve kilit simgesiyle
/// görünür; dokununca ilk iki cümle ve paketler gösterilir.
struct ParagraphListView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let section = model.activeSection
        let paragraphs = model.content.paragraphs(in: section).sorted { $0.order < $1.order }
        List {
            Section {
                ForEach(paragraphs) { paragraph in
                    NavigationLink {
                        ReadingView(paragraph: paragraph)
                    } label: {
                        row(paragraph)
                    }
                }
            } footer: {
                Text(model.contentSummary(section))
            }
        }
        .navigationTitle("Paragraflar")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ paragraph: Paragraph) -> some View {
        let locked = model.isLocked(paragraph)
        let read = model.paragraphProgress(paragraph.id)?.readOn != nil
        let wordCount = Set(paragraph.targets.map(\.wordID)).count
        return HStack(spacing: 12) {
            Text(String(format: "%02d", paragraph.order))
                .font(.callout.monospacedDigit().weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(paragraph.title).font(.headline)
                Text("\(wordCount) hedef kelime").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            if locked {
                Image(systemName: "lock.fill").foregroundStyle(.secondary).accessibilityLabel("kilitli")
            } else if read {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityLabel("okundu")
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// Bugün ekranındaki ek çalışma bağlantıları. Günlük plana sayılmaz.
struct ExtraPracticeSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            NavigationLink {
                MockExamListView()
            } label: {
                PracticeRow(icon: "timer", title: "Deneme sınavı", detail: "80 soru · 180 dakika · sınav biçiminde")
            }
            NavigationLink {
                ParagraphListView()
            } label: {
                PracticeRow(icon: "books.vertical", title: "Paragraflar", detail: "Bölümdeki bütün okuma parçaları")
            }
            NavigationLink {
                PracticeSessionView(title: "Çeviri", emptyText: "Çeviri soruları okuduğun paragraflardan gelir. Önce bir paragraf oku.") {
                    model.practiceExercises(.translation, count: 10)
                }
            } label: {
                PracticeRow(icon: "character.bubble", title: "Çeviri", detail: "İngilizce ↔ Türkçe, okuduğun paragraflardan")
            }
            NavigationLink {
                PracticeSessionView(title: "Bağlaç", emptyText: "Bu bölümde soru üretilemedi.") {
                    model.practiceExercises(.connector, count: 10)
                }
            } label: {
                PracticeRow(icon: "link", title: "Bağlaç boşluğu", detail: "however, whereas, unless, despite…")
            }
            NavigationLink {
                PracticeSessionView(title: "Edat ve kalıp", emptyText: "Bu bölümde soru üretilemedi.") {
                    model.practiceExercises(.preposition, count: 10)
                }
            } label: {
                PracticeRow(icon: "puzzlepiece", title: "Edat ve kalıp boşluğu", detail: "depend on, exposure to, cope with…")
            }
        } header: {
            Text("Ek çalışma")
        } footer: {
            Text("Ek çalışmalar günlük plana sayılmaz. Yanlış yaptıkların Kelimeler sekmesindeki Yanlış listesine girer.")
        }
    }
}

struct PracticeRow: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).frame(width: 28).foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

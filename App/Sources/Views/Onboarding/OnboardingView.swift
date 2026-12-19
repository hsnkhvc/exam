import SwiftUI
import VocabCore

/// İlk açılış: bölüm → sınav tarihi → seviye testi (FR-01, FR-02).
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @State private var step = Step.welcome
    @State private var section: ExamSection = .health

    enum Step { case welcome, section, exam, levelIntro, levelTest }

    var body: some View {
        NavigationStack {
            Group {
                switch step {
                case .welcome: welcome
                case .section: sectionChoice
                case .exam:
                    ExamPickerView(section: section) { id, name, date in
                        model.setExam(for: section, id: id, name: name, date: date)
                        step = .levelIntro
                    }
                case .levelIntro: levelIntro
                case .levelTest:
                    LevelTestView(section: section) { result in
                        model.applyLevelResult(result, section: section)
                        model.completeOnboarding(section: section)
                    }
                }
            }
            .animation(.default, value: step)
        }
    }

    private var welcome: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "book.pages")
                .font(.system(size: 64))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text("Akademik kelimeleri gerçek metin içinde öğren")
                .font(.title.bold())
                .multilineTextAlignment(.center)
            Text("Her gün kısa bir akademik paragraf oku, içindeki kelime ve kalıpları öğren, anladığını sına ve aralıklı tekrarla pekiştir. Günde 15–20 dakika yeter.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Text("Hesap açman gerekmez, reklam yok.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                step = .section
            } label: {
                Text("Başla").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(24)
    }

    private var sectionChoice: some View {
        List {
            Section {
                ForEach(ExamSection.allCases) { s in
                    Button {
                        section = s
                        step = .exam
                    } label: {
                        HStack {
                            Image(systemName: s.symbolName).frame(width: 32)
                            VStack(alignment: .leading) {
                                Text(s.title).font(.headline)
                                Text("\(model.content.words(in: s).count) kelime · \(model.content.paragraphs(in: s).count) paragraf")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                        }
                    }
                    .foregroundStyle(.primary)
                }
            } header: {
                Text("Hangi sınava hazırlanıyorsun?")
            } footer: {
                Text("Bölümü daha sonra Ayarlar’dan değiştirebilirsin; her bölümün ilerlemesi ayrı saklanır.")
            }
        }
        .navigationTitle("Bölüm seç")
    }

    private var levelIntro: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "checklist")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text("Seviye belirleme testi").font(.title2.bold())
            Text("20 soruluk kısa bir test: 7 temel, 7 akademik ve 6 alan terimi. Bildiğin bantlardaki kelimeler planda öne çıkmaz, uzun aralıkla tekrara girer.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                step = .levelTest
            } label: {
                Text("Teste başla").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            Button("Testi atla (Başlangıç seviyesinden başla)") {
                model.applyLevelResult(LevelTest.skipped, section: section)
                model.completeOnboarding(section: section)
            }
        }
        .padding(24)
        .navigationTitle(section.title)
    }
}

/// Sınav seçimi: 2027 tarihleri hazır gelir, özel tarih girilebilir (FR-01, FR-13).
struct ExamPickerView: View {
    let section: ExamSection
    let onPick: (_ id: String, _ name: String, _ date: Day) -> Void

    @State private var customDate = Calendar.current.date(byAdding: .month, value: 3, to: Date()) ?? Date()
    @State private var useCustom = false

    var body: some View {
        let today = Day.today()
        let upcoming = ExamCalendar.upcoming(after: today)
        Form {
            Section {
                ForEach(upcoming) { exam in
                    Button {
                        onPick(exam.id, exam.name, exam.date)
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(exam.name).font(.headline)
                                Text(exam.date.startDate().formatted(date: .long, time: .omitted))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(today.days(until: exam.date)) gün").foregroundStyle(.secondary)
                            if exam.id == ExamCalendar.suggested(for: section).id {
                                Text("Önerilen").font(.caption).padding(4)
                                    .background(Capsule().fill(Color.accentColor.opacity(0.15)))
                            }
                        }
                    }
                    .foregroundStyle(.primary)
                }
            } header: {
                Text("Sınav tarihi")
            }
            Section {
                Toggle("Başka bir tarih gir", isOn: $useCustom)
                if useCustom {
                    DatePicker("Sınav günü", selection: $customDate, in: Date()..., displayedComponents: .date)
                    Button("Bu tarihi kullan") {
                        onPick(ExamCalendar.customID, "Sınavım", Day(customDate))
                    }
                }
            } footer: {
                Text("Günlük yeni kelime sayısı sınava kalan güne göre hesaplanır; son 7 gün yalnızca tekrar ve paragraf verilir.")
            }
        }
        .navigationTitle("Sınavını seç")
    }
}

import StoreKit
import SwiftUI
import VocabCore

/// Bugün ekranı: geri sayım, seri ve dört plan maddesi (FR-03, FR-13).
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var showExamPicker = false
    @State private var showPaywall = false
    @Environment(\.requestReview) private var requestReview

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            List {
                header
                if model.countdown.isPast {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Sınav tarihin geçti", systemImage: "calendar.badge.exclamationmark").font(.headline)
                            Text("İlerlemen korunuyor. Çalışmaya devam etmek için yeni bir sınav seç.")
                                .foregroundStyle(.secondary)
                            Button("Yeni sınav seç") { showExamPicker = true }
                                .buttonStyle(.borderedProminent)
                        }
                        .padding(.vertical, 4)
                    }
                }
                if let record = model.planRecord {
                    planSection(record)
                } else {
                    Text("Plan hazırlanıyor…")
                }
                ExtraPracticeSection()
            }
            .navigationTitle("Bugün")
            .onChange(of: model.planRecord?.isComplete ?? false) { wasComplete, isComplete in
                // Plan bu ekrandayken tamamlandığında, kutlama göründükten biraz sonra sor.
                guard isComplete, !wasComplete, model.consumeReviewPrompt() else { return }
                Task {
                    try? await Task.sleep(for: .seconds(1.5))
                    requestReview()
                }
            }
            .navigationDestination(isPresented: $model.showLinkedReview) {
                ReviewView()
            }
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .sheet(isPresented: $showExamPicker) {
                NavigationStack {
                    ExamPickerView(section: model.activeSection) { id, name, date in
                        model.setExam(for: model.activeSection, id: id, name: name, date: date)
                        showExamPicker = false
                    }
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { showExamPicker = false } }
                    }
                }
            }
        }
    }

    private var header: some View {
        Section {
            HStack(spacing: 16) {
                ZStack {
                    ProgressRing(value: model.planRecord?.completion ?? 0)
                    Text(Formatting.percent(model.planRecord?.completion ?? 0))
                        .font(.caption.bold())
                }
                .frame(width: 64, height: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.activeSection.title).font(.subheadline).foregroundStyle(.secondary)
                    Text(model.countdown.text).font(.title2.bold())
                    Text(model.examName).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                VStack {
                    Image(systemName: "flame.fill").foregroundStyle(.orange)
                    Text("\(model.streak)").font(.headline)
                    Text("gün").font(.caption2).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Seri \(model.streak) gün")
            }
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder
    private func planSection(_ record: DailyPlanRecord) -> some View {
        let plan = record.plan
        Section {
            if let pid = plan.paragraphID, let paragraph = model.content.paragraphsByID[pid] {
                NavigationLink {
                    ReadingView(paragraph: paragraph, fromPlan: true)
                } label: {
                    PlanRow(icon: "doc.text", title: "1 paragraf oku ve 3 soruyu yanıtla",
                            detail: paragraph.title, done: record.isDone(.paragraph))
                }
            }
            if plan.isFinalWeek {
                PlanRow(icon: "sparkles", title: "Yeni kelime yok",
                        detail: "Sınava son 7 gün: yalnızca tekrar ve paragraf.", done: true)
            } else if plan.newWordIDs.isEmpty {
                if model.hasLockedWords(plan.section) {
                    Button {
                        showPaywall = true
                    } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            PlanRow(icon: "lock", title: "Ücretsiz kelimeler bitti",
                                    detail: "Yeni kelimeler paketlere dahil.", done: true)
                            Text("Paketleri gör")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.accentColor)
                                .padding(.leading, 40)
                                .padding(.bottom, 4)
                        }
                    }
                    .tint(.primary)
                    .accessibilityIdentifier("today-paywall")
                } else {
                    PlanRow(icon: "plus.rectangle.on.rectangle", title: "Yeni kelime kalmadı",
                            detail: "Bu bölümün bütün kelimelerini gördün.", done: true)
                }
            } else {
                NavigationLink {
                    NewWordsView()
                } label: {
                    let learned = plan.newWordIDs.filter(record.progress.learnedNewWordIDs.contains).count
                    PlanRow(icon: "plus.rectangle.on.rectangle", title: "\(plan.newWordIDs.count) yeni kelime",
                            detail: "\(learned)/\(plan.newWordIDs.count) öğrenildi", done: record.isDone(.newWords))
                }
            }
            NavigationLink {
                ReviewView()
            } label: {
                PlanRow(icon: "arrow.triangle.2.circlepath",
                        title: plan.reviewTarget == 0 ? "Bugün tekrar yok" : "\(plan.reviewTarget) tekrar",
                        detail: "\(min(record.progress.reviewsDone, plan.reviewTarget))/\(plan.reviewTarget) · bekleyen \(model.pendingReviewCount)",
                        done: record.isDone(.review))
            }
            if plan.exerciseTarget > 0 {
                NavigationLink {
                    ExerciseView()
                } label: {
                    PlanRow(icon: "pencil.and.list.clipboard", title: "\(plan.exerciseTarget) alıştırma sorusu",
                            detail: "\(min(record.progress.exercisesDone, plan.exerciseTarget))/\(plan.exerciseTarget)",
                            done: record.isDone(.exercises))
                }
            }
        } header: {
            Text("Bugünkü plan")
        } footer: {
            if record.isComplete {
                Label("Bugünkü planı tamamladın. Serin \(model.streak) gün!", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
            } else {
                Text("Dört hedefin hepsi bitince serin bir artar. Plan gece yarısı yenilenir.")
            }
        }
    }
}

struct PlanRow: View {
    let icon: String
    let title: String
    let detail: String
    let done: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .frame(width: 28)
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(done ? .green : .secondary)
                .accessibilityLabel(done ? "tamamlandı" : "tamamlanmadı")
        }
        .padding(.vertical, 4)
    }
}

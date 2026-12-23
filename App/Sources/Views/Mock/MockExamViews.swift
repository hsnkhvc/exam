import SwiftUI
import VocabCore

/// Deneme listesi (FR-37): bölümün denemeleri, süren çözüm ve son sonuç.
struct MockExamListView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let exams = model.mockExams(model.activeSection)
        List {
            if exams.isEmpty {
                Text("Bu bölüm için henüz deneme yok.").foregroundStyle(.secondary)
            }
            Section {
                ForEach(exams) { exam in
                    NavigationLink {
                        MockExamDetailView(exam: exam)
                    } label: {
                        row(exam)
                    }
                }
            } footer: {
                Text("Denemeler özgün sorulardan oluşur; ÖSYM sorusu içermez. Sınav biçimi ve süresi gerçek sınavla aynıdır: 80 soru, 180 dakika. Her doğru 1,25 puan; yanlışlar doğruları götürmez.")
            }
        }
        .navigationTitle("Deneme sınavı")
    }

    private func row(_ exam: MockExam) -> some View {
        let open = model.openAttempt(exam)
        let last = model.finishedAttempts(exam).first
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("\(model.activeSection.title) · \(exam.title)").font(.headline)
                if let open {
                    Text("Sürüyor: \(open.answers.count)/\(exam.questions.count) yanıtlandı · \(MockClock.text(open.elapsedSeconds)) geçti")
                        .font(.subheadline).foregroundStyle(.orange)
                } else if let last {
                    Text("Son sonuç: \(last.correctCount) doğru · \(MockClock.points(last.correctCount)) puan")
                        .font(.subheadline).foregroundStyle(.secondary)
                } else {
                    Text("\(exam.questions.count) soru · \(exam.minutes) dakika").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if model.isLocked(exam) {
                Image(systemName: "lock.fill").foregroundStyle(.secondary).accessibilityLabel("kilitli")
            } else if exam.free && !model.hasPremium {
                Text("Ücretsiz").font(.caption.bold()).foregroundStyle(.green)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// Deneme hakkında bilgi, başlat / devam et ve geçmiş sonuçlar.
struct MockExamDetailView: View {
    @Environment(AppModel.self) private var model
    let exam: MockExam
    @State private var running: MockAttempt?
    @State private var showPaywall = false

    var body: some View {
        let open = model.openAttempt(exam)
        let finished = model.finishedAttempts(exam)
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(exam.section.title) · \(exam.title)").font(.title2.bold())
                    Text("\(exam.questions.count) soru · \(exam.minutes) dakika")
                        .foregroundStyle(.secondary)
                    Text("Süre yalnızca deneme ekranı açıkken işler; çıkarsan kaldığın yerden devam edersin. Yanıtların doğru olup olmadığı deneme bitince görünür.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                if model.isLocked(exam) {
                    Button("Paketleri gör") { showPaywall = true }
                        .buttonStyle(.borderedProminent)
                } else if let open {
                    Button {
                        running = open
                    } label: {
                        Label("Devam et (\(open.answers.count)/\(exam.questions.count))", systemImage: "play.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("mock-start")
                } else {
                    Button {
                        running = model.startAttempt(exam)
                    } label: {
                        Label(finished.isEmpty ? "Denemeye başla" : "Yeniden çöz", systemImage: "play.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("mock-start")
                }
            }
            Section("Soru dağılımı") {
                ForEach(kindCounts, id: \.0) { kind, count in
                    LabeledContent(kind.title, value: "\(count)")
                }
            }
            if !finished.isEmpty {
                Section("Sonuçlar") {
                    ForEach(finished) { attempt in
                        NavigationLink {
                            MockResultView(exam: exam, attempt: attempt)
                        } label: {
                            LabeledContent((attempt.finishedAt ?? attempt.startedAt).formatted(date: .abbreviated, time: .shortened),
                                           value: "\(attempt.correctCount) doğru · \(MockClock.points(attempt.correctCount)) puan")
                        }
                    }
                }
            }
        }
        .navigationTitle(exam.title)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $running) { attempt in
            MockExamSessionView(exam: exam, attempt: attempt)
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
    }

    private var kindCounts: [(MockQuestionKind, Int)] {
        var result: [(MockQuestionKind, Int)] = []
        for g in exam.groups {
            if let i = result.firstIndex(where: { $0.0 == g.kind }) { result[i].1 += g.questions.count }
            else { result.append((g.kind, g.questions.count)) }
        }
        return result
    }
}

enum MockClock {
    static func text(_ seconds: Int) -> String {
        let s = max(seconds, 0)
        return String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
    }

    static func points(_ correct: Int) -> String {
        let value = Double(correct) * MockExamFormat.pointsPerQuestion
        return value.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "tr_TR")))
    }
}

/// Süreli deneme ekranı: soru, şıklar, işaretleme, soru ızgarası, bitirme.
struct MockExamSessionView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    let exam: MockExam
    let attempt: MockAttempt

    @State private var index = 0
    @State private var answers: [String: Int] = [:]
    @State private var flagged: Set<String> = []
    @State private var elapsed = 0
    @State private var showGrid = false
    @State private var confirmFinish = false
    @State private var finished = false
    @State private var passageExpanded = false
    @Environment(\.horizontalSizeClass) private var sizeClass

    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private var questions: [MockQuestion] { exam.questions }
    private var remaining: Int { exam.minutes * 60 - elapsed }

    var body: some View {
        NavigationStack {
            Group {
                if finished {
                    MockResultView(exam: exam, attempt: attempt)
                } else {
                    questionView
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(finished ? "Kapat" : "Ara ver") {
                        persist()
                        dismiss()
                    }
                }
                if !finished {
                    ToolbarItem(placement: .principal) {
                        Label(MockClock.text(remaining), systemImage: "timer")
                            .labelStyle(.titleAndIcon)
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(remaining < 600 ? .red : .primary)
                            .accessibilityLabel("Kalan süre \(remaining / 60) dakika")
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Bitir") { confirmFinish = true }
                            .accessibilityIdentifier("mock-finish")
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear {
            load()
            UIApplication.shared.isIdleTimerDisabled = !finished  // Uzun parçayı okurken ekran kapanmasın.
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .onReceive(tick) { _ in
            guard !finished, scenePhase == .active else { return }
            elapsed += 1
            if elapsed % 15 == 0 { persist() }
            if remaining <= 0 { finish() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { persist() }
        }
        .alert("Denemeyi bitir", isPresented: $confirmFinish) {
            Button("Bitir", role: .destructive) { finish() }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            let empty = questions.count - answers.count
            Text(empty > 0 ? "\(empty) soru boş. Bitirince yanıtlar değiştirilemez." : "Bitirince yanıtlar değiştirilemez.")
        }
        .sheet(isPresented: $showGrid) {
            MockQuestionGrid(questions: questions, answers: answers, flagged: flagged, current: index) { i in
                index = i
                showGrid = false
            }
            .presentationDetents([.medium, .large])
        }
    }

    /// Parçalı sorularda parça yerinde kalır, yalnızca soru değişir: geniş ekranda yan yana, telefonda üstte.
    private var questionView: some View {
        let q = questions[index]
        let group = exam.group(of: q.id)
        return VStack(spacing: 0) {
            GeometryReader { geo in
                if let group, let passage = group.passage {
                    if sizeClass == .regular && geo.size.width > 700 {
                        HStack(spacing: 0) {
                            passagePane(group, passage).frame(width: geo.size.width * 0.5)
                            Divider()
                            questionPane(q, group: group)
                        }
                    } else {
                        VStack(spacing: 0) {
                            passagePane(group, passage)
                                .frame(height: geo.size.height * (passageExpanded ? 0.75 : 0.4))
                                .overlay(alignment: .bottomTrailing) { expandButton }
                            Divider()
                            questionPane(q, group: group)
                        }
                    }
                } else {
                    questionPane(q, group: group)
                }
            }
            .onChange(of: index) { _, _ in persist() }
            Divider()
            HStack {
                Button {
                    index -= 1
                } label: {
                    Label("Önceki", systemImage: "chevron.left")
                }
                .disabled(index == 0)
                Spacer()
                Button {
                    showGrid = true
                } label: {
                    Label("\(answers.count)/\(questions.count)", systemImage: "square.grid.3x3")
                }
                .accessibilityIdentifier("mock-grid")
                Spacer()
                if index + 1 < questions.count {
                    Button {
                        index += 1
                    } label: {
                        Label("Sonraki", systemImage: "chevron.right").labelStyle(TrailingIconLabelStyle())
                    }
                    .accessibilityIdentifier("mock-next")
                } else {
                    Button("Bitir") { confirmFinish = true }
                }
            }
            .padding()
            .background(.bar)
        }
    }

    private var expandButton: some View {
        Button {
            withAnimation { passageExpanded.toggle() }
        } label: {
            Image(systemName: passageExpanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                .font(.footnote.weight(.semibold))
                .padding(10)
                .background(.regularMaterial, in: Circle())
        }
        .padding(8)
        .accessibilityLabel(passageExpanded ? "Parçayı küçült" : "Parçayı büyüt")
        .accessibilityIdentifier("mock-passage-size")
    }

    private func passagePane(_ group: MockGroup, _ passage: String) -> some View {
        ScrollView {
            Text(passage)
                .font(.callout)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .padding(.bottom, 32)
        }
        .background(Color(.secondarySystemBackground))
        .id(group.questions.first?.id ?? "")  // Yeni parçada başa döner, aynı parçada yerinde kalır.
        .accessibilityIdentifier("mock-passage")
    }

    private func questionPane(_ q: MockQuestion, group: MockGroup?) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Soru \(q.number)/\(questions.count) · \(group?.kind.title ?? "")")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        if flagged.contains(q.id) { flagged.remove(q.id) } else { flagged.insert(q.id) }
                    } label: {
                        Label(flagged.contains(q.id) ? "İşaretli" : "Sonra bak",
                              systemImage: flagged.contains(q.id) ? "flag.fill" : "flag")
                            .font(.caption)
                    }
                    .tint(.orange)
                }
                if let group {
                    Text(group.kind.instruction).font(.footnote).foregroundStyle(.secondary)
                }
                if !q.prompt.isEmpty {
                    Text(q.prompt).font(.body.weight(.semibold))
                } else {
                    Text("(\(q.number)) numaralı boşluğa uygun ifade hangisidir?").font(.body.weight(.semibold))
                }
                ForEach(Array(q.options.enumerated()), id: \.offset) { i, option in
                    OptionButton(letter: OptionButton.letter(i), text: option,
                                 state: answers[q.id] == i ? .chosen : .idle) {
                        if answers[q.id] == i { answers[q.id] = nil } else { answers[q.id] = i }
                    }
                }
            }
            .padding()
            .readableWidth()
        }
        .id(q.id)  // Her soru baştan başlar.
    }

    private func load() {
        answers = attempt.answers
        flagged = attempt.flagged
        elapsed = attempt.elapsedSeconds
        index = min(max(attempt.currentIndex, 0), questions.count - 1)
        finished = attempt.finishedAt != nil
    }

    private func persist() {
        guard attempt.finishedAt == nil else { return }
        attempt.answers = answers
        attempt.flagged = flagged
        attempt.elapsedSeconds = elapsed
        attempt.currentIndex = index
        model.saveAttempt(attempt)
    }

    private func finish() {
        persist()
        model.finish(attempt, exam: exam)
        finished = true
        UIApplication.shared.isIdleTimerDisabled = false
    }
}

struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.title
            configuration.icon
        }
    }
}

/// Soru ızgarası: yanıtlanan, boş ve işaretli sorular; dokununca soruya gider.
struct MockQuestionGrid: View {
    let questions: [MockQuestion]
    let answers: [String: Int]
    let flagged: Set<String>
    let current: Int
    let select: (Int) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 8)], spacing: 8) {
                    ForEach(Array(questions.enumerated()), id: \.offset) { i, q in
                        Button { select(i) } label: {
                            VStack(spacing: 2) {
                                Text("\(q.number)").font(.callout.monospacedDigit().weight(.semibold))
                                Text(answers[q.id].map { OptionLetters.letter($0) } ?? "–").font(.caption2)
                            }
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(RoundedRectangle(cornerRadius: 10)
                                .fill(answers[q.id] != nil ? Color.accentColor.opacity(0.18) : Color(.secondarySystemBackground)))
                            .overlay(RoundedRectangle(cornerRadius: 10)
                                .stroke(i == current ? Color.accentColor : (flagged.contains(q.id) ? .orange : .clear), lineWidth: 2))
                            .overlay(alignment: .topTrailing) {
                                if flagged.contains(q.id) {
                                    Image(systemName: "flag.fill").font(.system(size: 9)).foregroundStyle(.orange).padding(4)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Soru \(q.number)\(answers[q.id] != nil ? ", yanıtlandı" : ", boş")\(flagged.contains(q.id) ? ", işaretli" : "")")
                    }
                }
                .padding()
            }
            .navigationTitle("Sorular")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// Deneme sonucu: doğru, yanlış, boş, puan karşılığı ve türlere göre döküm.
struct MockResultView: View {
    let exam: MockExam
    let attempt: MockAttempt

    var body: some View {
        let result = MockExamResult(exam: exam, answers: attempt.answers)
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text("\(MockClock.points(result.correct)) puan karşılığı")
                        .font(.largeTitle.bold())
                        .accessibilityIdentifier("mock-score")
                    HStack(spacing: 16) {
                        stat("Doğru", result.correct, .green)
                        stat("Yanlış", result.wrong, .red)
                        stat("Boş", result.empty, .secondary)
                    }
                    Text("Süre: \(MockClock.text(attempt.elapsedSeconds))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            } footer: {
                Text("Her doğru 1,25 puan; yanlışlar doğruları götürmez. Bu sonuç sınav biçimine göre hesaplanır, gerçek sınavdaki puanını tahmin etmez.")
            }
            Section("Türlere göre") {
                ForEach(result.byKind, id: \.kind) { k in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(k.kind.title)
                            Spacer()
                            Text("\(k.correct)/\(k.total)").monospacedDigit().foregroundStyle(.secondary)
                        }
                        ProgressView(value: Double(k.correct), total: Double(max(k.total, 1)))
                            .tint(Double(k.correct) / Double(max(k.total, 1)) >= 0.6 ? .green : .orange)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            Section {
                NavigationLink("Soruları incele") {
                    MockReviewList(exam: exam, answers: attempt.answers)
                }
                .accessibilityIdentifier("mock-review")
            } footer: {
                Text("Yanlış yaptığın sorular Kelimeler sekmesindeki Yanlış listesine de eklendi.")
            }
        }
        .navigationTitle("Sonuç")
    }

    private func stat(_ title: String, _ value: Int, _ color: Color) -> some View {
        VStack(alignment: .leading) {
            Text("\(value)").font(.title2.bold().monospacedDigit()).foregroundStyle(color)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct MockReviewList: View {
    enum Filter: String, CaseIterable { case all = "Tümü", wrong = "Yanlış", empty = "Boş" }
    let exam: MockExam
    let answers: [String: Int]
    @State private var filter: Filter = .wrong

    var body: some View {
        List {
            Picker("Göster", selection: $filter) {
                ForEach(Filter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            ForEach(items, id: \.id) { q in
                NavigationLink {
                    MockQuestionReview(exam: exam, question: q, chosen: answers[q.id])
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: icon(q)).foregroundStyle(color(q))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Soru \(q.number) · \(exam.group(of: q.id)?.kind.title ?? "")")
                                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            Text(q.prompt.isEmpty ? "(\(q.number)) numaralı boşluk" : q.prompt).lineLimit(2)
                        }
                    }
                }
            }
        }
        .navigationTitle("Sorular")
    }

    private var items: [MockQuestion] {
        exam.questions.filter { q in
            switch filter {
            case .all: return true
            case .wrong: return answers[q.id].map { $0 != q.answer } ?? false
            case .empty: return answers[q.id] == nil
            }
        }
    }

    private func icon(_ q: MockQuestion) -> String {
        guard let a = answers[q.id] else { return "circle.dashed" }
        return a == q.answer ? "checkmark.circle.fill" : "xmark.circle.fill"
    }

    private func color(_ q: MockQuestion) -> Color {
        guard let a = answers[q.id] else { return .secondary }
        return a == q.answer ? .green : .red
    }
}

struct MockQuestionReview: View {
    let exam: MockExam
    let question: MockQuestion
    let chosen: Int?

    var body: some View {
        let group = exam.group(of: question.id)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Soru \(question.number) · \(group?.kind.title ?? "")")
                    .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                if chosen == nil {
                    Text("Bu soruyu boş bıraktın.").font(.footnote).foregroundStyle(.secondary)
                }
                if let passage = group?.passage {
                    Text(passage)
                        .font(.callout)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
                }
                Text(question.prompt.isEmpty ? "(\(question.number)) numaralı boşluğa uygun ifade hangisidir?" : question.prompt)
                    .font(.body.weight(.semibold))
                ForEach(Array(question.options.enumerated()), id: \.offset) { i, option in
                    OptionButton(letter: OptionButton.letter(i), text: option,
                                 state: OptionButton.state(index: i, selected: chosen ?? question.answer, correct: question.answer)) {}
                }
                Text(question.explanation)
                    .font(.callout)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(.tertiarySystemBackground)))
                ReportButton(kind: .question, contentID: question.id)
            }
            .padding()
            .readableWidth()
        }
        .navigationTitle("Soru \(question.number)")
        .navigationBarTitleDisplayMode(.inline)
    }
}

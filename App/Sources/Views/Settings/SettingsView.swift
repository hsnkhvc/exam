import SwiftUI
import VocabCore

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var setupSection: ExamSection?
    @State private var showExamPicker = false
    @State private var showLevelTest = false
    @State private var showPaywall = false
    @AppStorage(AppModel.prepositionHintKey) private var prepositionHint = true

    var body: some View {
        NavigationStack {
            Form {
                sectionPart
                reminderPart
                Section {
                    Toggle("Edat sorularında Türkçe ipucu", isOn: $prepositionHint)
                } header: {
                    Text("Alıştırma")
                } footer: {
                    Text("Açıkken edat ve kalıp sorularının altında kalıbın Türkçesi görünür.")
                }
                purchasePart
                Section("Eşitleme") {
                    Label(model.cloudEnabled ? "iCloud ile eşitleniyor" : "iCloud kapalı; ilerleme yalnızca bu cihazda",
                          systemImage: model.cloudEnabled ? "icloud" : "icloud.slash")
                }
                Section {
                    Link(destination: AppModel.appStoreReviewURL) {
                        Label("Uygulamayı puanla", systemImage: "star")
                    }
                    NavigationLink("Hakkında") { AboutView() }
                } footer: {
                    Text("Yorumun, uygulamayı başka adayların bulmasına yardım eder.")
                }
            }
            .navigationTitle("Ayarlar")
            .sheet(item: $setupSection) { section in
                SectionSetupView(section: section) { setupSection = nil }
            }
            .sheet(isPresented: $showExamPicker) {
                NavigationStack {
                    ExamPickerView(section: model.activeSection) { id, name, date in
                        model.setExam(for: model.activeSection, id: id, name: name, date: date)
                        showExamPicker = false
                    }
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { showExamPicker = false } } }
                }
            }
            .sheet(isPresented: $showLevelTest) {
                NavigationStack {
                    LevelTestView(section: model.activeSection) { result in
                        model.applyLevelResult(result, section: model.activeSection)
                        showLevelTest = false
                    }
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { showLevelTest = false } } }
                }
            }
            .sheet(isPresented: $showPaywall) { PaywallView() }
        }
    }

    private var sectionPart: some View {
        Section {
            Picker("Bölüm", selection: Binding(
                get: { model.activeSection },
                set: { newValue in
                    if model.isSectionSetUp(newValue) {
                        model.activeSection = newValue
                    } else {
                        setupSection = newValue
                    }
                })) {
                ForEach(ExamSection.allCases) { Text($0.title).tag($0) }
            }
            HStack {
                VStack(alignment: .leading) {
                    Text("Sınav")
                    Text("\(model.examName) · \(model.examDay.startDate().formatted(date: .long, time: .omitted))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Değiştir") { showExamPicker = true }
            }
            HStack {
                VStack(alignment: .leading) {
                    Text("Seviye")
                    Text(model.activeSectionSettings?.levelValue?.title ?? "Belirlenmedi")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Testi yeniden çöz") { showLevelTest = true }
            }
        } header: {
            Text("Çalışma")
        } footer: {
            Text("Her bölümün ilerlemesi ayrı saklanır.")
        }
    }

    private var reminderPart: some View {
        Section {
            Toggle("Günlük hatırlatma", isOn: Binding(
                get: { model.settings.reminderEnabled },
                set: { model.setReminder(enabled: $0, hour: model.settings.reminderHour, minute: model.settings.reminderMinute) }))
            if model.settings.reminderEnabled {
                DatePicker("Saat", selection: Binding(
                    get: {
                        Calendar.current.date(bySettingHour: model.settings.reminderHour, minute: model.settings.reminderMinute,
                                              second: 0, of: Date()) ?? Date()
                    },
                    set: { date in
                        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                        model.setReminder(enabled: true, hour: c.hour ?? 20, minute: c.minute ?? 0)
                    }), displayedComponents: .hourAndMinute)
            }
        } header: {
            Text("Hatırlatma")
        } footer: {
            Text("O günün planı tamamsa bildirim gönderilmez.")
        }
    }

    private var purchasePart: some View {
        Section {
            LabeledContent("Durum", value: model.purchases.statusText)
            Button("Paketleri gör") { showPaywall = true }
            Button("Satın alımları geri yükle") {
                Task {
                    await model.purchases.restore()
                    model.afterPurchasesChanged()
                }
            }
            .disabled(model.purchases.isWorking)
            if let message = model.purchases.message {
                Text(message).font(.footnote).foregroundStyle(.secondary)
            }
        } header: {
            Text("Satın alımlar")
        }
    }
}

/// Henüz kurulmamış bir bölüme geçerken sınav ve seviye seçimi.
struct SectionSetupView: View {
    @Environment(AppModel.self) private var model
    let section: ExamSection
    let onDone: () -> Void
    @State private var examChosen = false

    var body: some View {
        NavigationStack {
            Group {
                if !examChosen {
                    ExamPickerView(section: section) { id, name, date in
                        model.setExam(for: section, id: id, name: name, date: date)
                        examChosen = true
                    }
                } else {
                    LevelTestView(section: section) { result in
                        model.applyLevelResult(result, section: section)
                        model.activeSection = section
                        onDone()
                    }
                    .toolbar {
                        ToolbarItem(placement: .primaryAction) {
                            Button("Atla") {
                                model.applyLevelResult(LevelTest.skipped, section: section)
                                model.activeSection = section
                                onDone()
                            }
                        }
                    }
                }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { onDone() } } }
        }
    }
}

struct AboutView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            Section {
                Text("YDS ve YÖKDİL adayları için akademik kelime ve okuma uygulaması. Uygulama sınav puanı vaat etmez, ÖSYM sorusu içermez ve deneme sınavı sunmaz; bütün metin ve sorular özgün olarak yazılmıştır.")
            }
            Section("Kaynaklar") {
                Text("Kelime seçimi, Creative Commons Attribution-ShareAlike 4.0 lisanslı New General Service List (NGSL) ve New Academic Word List (NAWL) listelerine ve alan terimlerine dayanır. NGSL ve NAWL: Browne, C., Culligan, B. ve Phillips, J.")
                Link("newgeneralservicelist.com", destination: URL(string: "https://www.newgeneralservicelist.com/word-lists")!)
            }
            Section("Yasal") {
                Link("Gizlilik politikası", destination: LegalLinks.privacy)
                Link("Kullanım şartları", destination: LegalLinks.terms)
                Text("Hesap, reklam ve üçüncü taraf analiz aracı yok. Fotoğraflar işlendikten sonra silinir. İlerlemen yalnızca kendi iCloud hesabında saklanır.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section("Sürüm") {
                LabeledContent("Uygulama", value: model.appVersion)
                LabeledContent("İçerik", value: model.content.version)
                    .font(.footnote)
            }
        }
        .navigationTitle("Hakkında")
    }
}

enum LegalLinks {
    // Metinler legal/ klasöründe; sayfalar herkese açık paylaşılmalı (bkz. docs/YAYIN_KONTROL.md).
    static let privacy = URL(string: "https://claude.ai/artifact/LTv5ffuQEs4H2XZvC65d8r")!
    static let terms = URL(string: "https://claude.ai/artifact/CFjJvTuN3zkVNbbg1dpZkV")!
}

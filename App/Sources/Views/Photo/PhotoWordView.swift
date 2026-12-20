import AVFoundation
import PhotosUI
import SwiftUI
import Translation
import VocabCore

/// Fotoğraftan kelime ekleme (FR-11, T-01…T-08). Fotoğraf yalnızca bellekte işlenir, saklanmaz.
struct PhotoWordView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var cameraDenied = false
    @State private var working = false
    @State private var outcome: TextRecognizer.Outcome?
    @State private var selectedToken: TextProcessing.Token?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button {
                            Task { await openCamera() }
                        } label: {
                            Label("Fotoğraf çek", systemImage: "camera")
                        }
                    }
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label("Galeriden seç", systemImage: "photo.on.rectangle")
                    }
                } footer: {
                    Text("Metin cihazında tanınır; fotoğraf saklanmaz ve hiçbir yere gönderilmez.")
                }
                if working {
                    HStack {
                        ProgressView()
                        Text("Metin tanınıyor…")
                    }
                }
                if let outcome {
                    resultSection(outcome)
                }
            }
            .navigationTitle("Fotoğraftan kelime")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Kapat") { dismiss() } }
            }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        await process(image)
                    } else {
                        outcome = .nothingRecognized
                    }
                    pickerItem = nil
                }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker { image in
                    showCamera = false
                    if let image { Task { await process(image) } }
                }
                .ignoresSafeArea()
            }
            .alert("Kamera izni gerekli", isPresented: $cameraDenied) {
                Button("Ayarlar’ı aç") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                Button("Vazgeç", role: .cancel) {}
            } message: {
                Text("Sayfanın fotoğrafını çekebilmek için Ayarlar’dan kameraya izin ver. İstersen galeriden de fotoğraf seçebilirsin.")
            }
            .sheet(item: $selectedToken) { token in
                AddWordSheet(token: token)
            }
        }
    }

    @ViewBuilder
    private func resultSection(_ outcome: TextRecognizer.Outcome) -> some View {
        switch outcome {
        case .nothingRecognized:
            Section {
                Label("Daha net bir fotoğraf dene", systemImage: "camera.metering.unknown")
                Text("Sayfayı düz tut, ışığın yeterli olduğundan emin ol.").foregroundStyle(.secondary)
            }
        case .notEnglish:
            Section {
                Label("İngilizce kelime bulunamadı", systemImage: "character.bubble")
                Text("Fotoğraftaki metin İngilizce görünmüyor.").foregroundStyle(.secondary)
            }
        case .words(let tokens):
            Section {
                FlowLayout {
                    ForEach(tokens) { token in
                        Button {
                            selectedToken = token
                        } label: {
                            Text(token.text)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(Color.accentColor.opacity(token.isProperNounLike ? 0.06 : 0.14)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 6)
            } header: {
                Text("Eklemek istediğin kelimeye dokun")
            }
        }
    }

    private func openCamera() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showCamera = true
        case .notDetermined:
            if await AVCaptureDevice.requestAccess(for: .video) { showCamera = true } else { cameraDenied = true }
        default:
            cameraDenied = true
        }
    }

    private func process(_ image: UIImage) async {
        working = true
        outcome = nil
        outcome = await TextRecognizer.recognize(image)
        working = false
    }
}

/// Seçilen kelimenin kökü, kartı ya da çevirisi. Fotoğraftan ve paragraftan ekleme ortak kullanır.
struct AddWordSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let token: TextProcessing.Token
    /// Paragraftan açıldıysa kelimenin geçtiği cümle (İngilizce ve Türkçe).
    var sentence: Bilingual? = nil

    @State private var lemma = ""
    @State private var meaning = ""
    @State private var showSystemTranslation = false
    @State private var saved = false

    var body: some View {
        NavigationStack {
            Group {
                if let word = model.content.word(matching: lemma, preferring: model.activeSection) {
                    // Listemizdeki kelime: kendi kartımız açılır, çeviri çağrılmaz (T-06).
                    WordCardView(word: word)
                } else {
                    form
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Kapat") { dismiss() } }
            }
        }
        .onAppear {
            if lemma.isEmpty {
                lemma = token.isProperNounLike ? token.text : TextRecognizer.lemma(for: token.text, known: model.content.knownLemmas)
            }
        }
    }

    private var form: some View {
        Form {
            Section {
                LabeledContent(sentence == nil ? "Fotoğraftaki biçim" : "Metindeki biçim", value: token.text)
                TextField("Kök", text: $lemma)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } header: {
                Text("Kelime")
            } footer: {
                Text("Önerilen kök yanlışsa düzeltebilirsin.")
            }
            Section {
                TextField("Türkçe anlam", text: $meaning, axis: .vertical)
                translationControls
            } header: {
                Text("Anlam")
            } footer: {
                if token.isProperNounLike {
                    Text("Kısaltma ya da özel ad olabilir; anlamı boş bırakabilirsin.")
                }
            }
            if let sentence {
                Section {
                    Text(sentence.en).italic()
                    if !sentence.tr.isEmpty {
                        Text(sentence.tr).foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Geçtiği cümle")
                } footer: {
                    Text("Tekrar kartında örnek olarak görünür.")
                }
            }
            Section {
                Button(saved ? "Eklendi" : alreadyAdded ? "Listende zaten var" : "Listeme ve tekrara ekle", action: save)
                    .disabled(!canSave)
            }
        }
        .toolbar {
            // Yarım yükseklikteki pencerede de kaydırmadan görünsün.
            ToolbarItem(placement: .confirmationAction) {
                Button(alreadyAdded ? "Listede" : "Ekle", action: save)
                    .disabled(!canSave)
                    .accessibilityIdentifier("add-personal-word")
            }
        }
        .navigationTitle(lemma)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var alreadyAdded: Bool { model.personalWord(lemma: lemma) != nil }
    private var canSave: Bool { !lemma.trimmingCharacters(in: .whitespaces).isEmpty && !saved && !alreadyAdded }

    private func save() {
        guard canSave else { return }
        model.addPersonalWord(text: token.text, lemma: lemma.trimmingCharacters(in: .whitespaces),
                              meaning: meaning.trimmingCharacters(in: .whitespacesAndNewlines),
                              source: sentence == nil ? "fotograf" : "paragraf",
                              sentence: sentence)
        saved = true
        dismiss()
    }

    /// iOS 18: cihaz içi çeviri; iOS 17.4–17.x: Apple çeviri penceresi; daha eskisi: kullanıcı yazar (T-07).
    @ViewBuilder
    private var translationControls: some View {
        if token.isProperNounLike {
            EmptyView()
        } else if #available(iOS 18.0, *) {
            OnDeviceTranslation(text: lemma, result: $meaning)
        } else if #available(iOS 17.4, *) {
            Button {
                showSystemTranslation = true
            } label: {
                Label("Apple Çeviri ile çevir", systemImage: "translate")
            }
            .translationPresentation(isPresented: $showSystemTranslation, text: lemma) { translated in
                meaning = translated
            }
        } else {
            Text("Bu iOS sürümünde çeviri yok; anlamı kendin yaz.").font(.footnote).foregroundStyle(.secondary)
        }
    }
}

@available(iOS 18.0, *)
struct OnDeviceTranslation: View {
    let text: String
    @Binding var result: String
    @State private var configuration: TranslationSession.Configuration?
    @State private var failed = false

    var body: some View {
        Button {
            if configuration == nil {
                configuration = TranslationSession.Configuration(source: Locale.Language(identifier: "en"),
                                                                 target: Locale.Language(identifier: "tr"))
            } else {
                configuration?.invalidate()
            }
        } label: {
            Label("Cihazda çevir", systemImage: "translate")
        }
        .translationTask(configuration) { session in
            do {
                let response = try await session.translate(text)
                result = response.targetText
                failed = false
            } catch {
                failed = true
            }
        }
        if failed {
            Text("Çeviri yapılamadı. Dil paketinin ilk indirilmesi için internet gerekebilir; anlamı kendin de yazabilirsin.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

/// Kamera (UIImagePickerController).
struct CameraPicker: UIViewControllerRepresentable {
    let onFinish: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (UIImage?) -> Void
        init(onFinish: @escaping (UIImage?) -> Void) { self.onFinish = onFinish }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onFinish(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil)
        }
    }
}

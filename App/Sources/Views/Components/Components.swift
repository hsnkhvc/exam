import SwiftUI
import VocabCore

extension View {
    /// iPad'de satırların okunabilir genişlikte kalması için.
    func readableWidth(_ width: CGFloat = 720) -> some View {
        frame(maxWidth: width, alignment: .leading).frame(maxWidth: .infinity)
    }
}

/// Telaffuz düğmesi (FR-10).
struct SpeakButton: View {
    let text: String
    var label: String = "Seslendir"

    var body: some View {
        Button {
            Speaker.shared.speak(text)
        } label: {
            Image(systemName: "speaker.wave.2")
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("\(label): \(text)")
    }
}

/// Hata bildir düğmesi (FR-19): içerik kimliği ve sürümle e-posta taslağı açar.
struct ReportButton: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    let kind: ErrorReport.Kind
    let contentID: String

    var body: some View {
        Button {
            if let url = model.reportURL(kind: kind, contentID: contentID) { openURL(url) }
        } label: {
            Label("Hata bildir", systemImage: "exclamationmark.bubble")
        }
    }
}

enum OptionState {
    case idle, selectedCorrect, selectedWrong, revealCorrect, dimmed
    /// Denemede işaretlenen şık: doğru ya da yanlış gösterilmez.
    case chosen
}

/// Çoktan seçmeli şık.
struct OptionButton: View {
    let letter: String
    let text: String
    let state: OptionState
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Text(letter)
                    .font(.headline)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(badgeColor.opacity(0.18)))
                    .foregroundStyle(badgeColor)
                Text(text)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let icon {
                    Image(systemName: icon).foregroundStyle(badgeColor)
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(borderColor, lineWidth: 2))
            .opacity(state == .dimmed ? 0.6 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(letter) şıkkı: \(text)\(accessibilitySuffix)")
    }

    private var badgeColor: Color {
        switch state {
        case .selectedCorrect, .revealCorrect: return .green
        case .selectedWrong: return .red
        default: return .accentColor
        }
    }

    private var borderColor: Color {
        switch state {
        case .selectedCorrect, .revealCorrect: return .green
        case .selectedWrong: return .red
        case .chosen: return .accentColor
        default: return .clear
        }
    }

    private var icon: String? {
        switch state {
        case .selectedCorrect, .revealCorrect: return "checkmark.circle.fill"
        case .selectedWrong: return "xmark.circle.fill"
        case .chosen: return "circle.inset.filled"
        default: return nil
        }
    }

    private var accessibilitySuffix: String {
        switch state {
        case .selectedCorrect: return ", doğru"
        case .selectedWrong: return ", yanlış"
        case .revealCorrect: return ", doğru cevap"
        case .chosen: return ", seçili"
        default: return ""
        }
    }

    static func letter(_ index: Int) -> String { ["A", "B", "C", "D", "E", "F"][min(index, 5)] }

    static func state(index: Int, selected: Int?, correct: Int) -> OptionState {
        guard let selected else { return .idle }
        if index == selected { return index == correct ? .selectedCorrect : .selectedWrong }
        if index == correct { return .revealCorrect }
        return .dimmed
    }
}

struct ProgressRing: View {
    let value: Double
    var lineWidth: CGFloat = 8

    var body: some View {
        ZStack {
            Circle().stroke(Color.accentColor.opacity(0.2), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, value)))
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .accessibilityElement()
        .accessibilityLabel("Tamamlanma \(Formatting.percent(value))")
    }
}

/// Kelimeleri satır satır dizen basit akış yerleşimi (fotoğraf kelimeleri, eş anlamlılar).
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > width && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxX, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

struct Chip: View {
    let text: String
    var systemImage: String?

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage { Image(systemName: systemImage) }
            Text(text)
        }
        .font(.subheadline)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(Color.accentColor.opacity(0.12)))
    }
}

/// Ücretli içerik kilidi.
struct LockedContentView: View {
    @Environment(AppModel.self) private var model
    @State private var showPaywall = false
    var section: ExamSection? = nil

    var body: some View {
        ContentUnavailableView {
            Label("Bu içerik paketlere dahil", systemImage: "lock")
        } description: {
            if let section {
                Text(model.contentSummary(section))
            } else {
                Text("Ücretsiz kullanımda her bölümün ilk 100 kelimesi ve 5 paragrafı açıktır.")
            }
        } actions: {
            Button("Paketleri gör") { showPaywall = true }
                .buttonStyle(.borderedProminent)
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
    }
}


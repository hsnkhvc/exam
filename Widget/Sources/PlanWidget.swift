import SwiftUI
import VocabCore
import WidgetKit

struct PlanEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct PlanProvider: TimelineProvider {
    func placeholder(in context: Context) -> PlanEntry {
        PlanEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (PlanEntry) -> Void) {
        completion(PlanEntry(date: Date(), snapshot: context.isPreview ? .placeholder : load() ?? .placeholder))
    }

    /// Şimdiki giriş ve gece yarısı girişi: kalan gün ve tamamlanma oranı gün dönünce güncellenir.
    func getTimeline(in context: Context, completion: @escaping (Timeline<PlanEntry>) -> Void) {
        let snapshot = load() ?? .placeholder
        let now = Date()
        let midnight = Calendar.current.nextDate(after: now, matching: DateComponents(hour: 0, minute: 0), matchingPolicy: .nextTime)
            ?? now.addingTimeInterval(3600)
        let entries = [PlanEntry(date: now, snapshot: snapshot), PlanEntry(date: midnight, snapshot: snapshot)]
        completion(Timeline(entries: entries, policy: .after(midnight.addingTimeInterval(60))))
    }

    private func load() -> WidgetSnapshot? {
        guard let data = UserDefaults(suiteName: WidgetSnapshot.appGroup)?.data(forKey: WidgetSnapshot.storageKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
}

struct PlanWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PlanEntry

    var body: some View {
        let today = Day(entry.date)
        switch family {
        case .systemMedium:
            MediumView(snapshot: entry.snapshot, today: today)
        default:
            SmallView(snapshot: entry.snapshot, today: today)
        }
    }
}

/// Küçük boy: kalan gün ve bugünkü planın tamamlanma oranı.
struct SmallView: View {
    let snapshot: WidgetSnapshot
    let today: Day

    var body: some View {
        let days = snapshot.daysLeft(on: today)
        let completion = snapshot.completion(on: today)
        VStack(alignment: .leading, spacing: 6) {
            Text(snapshot.examName).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(days >= 0 ? "\(days)" : "—").font(.system(size: 40, weight: .bold, design: .rounded))
                Text("gün").font(.headline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Text("Bugün \(Formatting.percent(completion))").font(.caption.bold())
            ProgressView(value: completion).tint(.accentColor)
        }
        .widgetURL(DeepLink.today.url)
        .containerBackground(.fill.tertiary, for: .widget)
        .accessibilityElement(children: .combine)
    }
}

/// Orta boy: günün kelimesi, bir kalıbı ve bekleyen tekrar sayısı.
struct MediumView: View {
    let snapshot: WidgetSnapshot
    let today: Day

    var body: some View {
        HStack(spacing: 16) {
            if let word = snapshot.wordOfDay {
                Link(destination: DeepLink.word(word.id).url) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Günün kelimesi").font(.caption2).foregroundStyle(.secondary)
                        Text(word.word).font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.7)
                        Text(word.meaning).font(.subheadline).lineLimit(1)
                        if let pattern = word.pattern {
                            Text(pattern).font(.caption.italic()).foregroundStyle(.secondary).lineLimit(1)
                        }
                        if let tr = word.patternTr {
                            Text(tr).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Link(destination: DeepLink.review.url) {
                VStack(spacing: 4) {
                    Text("\(snapshot.pendingReviews)").font(.system(size: 34, weight: .bold, design: .rounded))
                    Text("bekleyen\ntekrar").font(.caption2).multilineTextAlignment(.center).foregroundStyle(.secondary)
                    Text("\(snapshot.daysLeft(on: today)) gün").font(.caption2.bold())
                }
                .frame(width: 80)
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct PlanWidget: Widget {
    let kind = "PlanWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PlanProvider()) { entry in
            PlanWidgetView(entry: entry)
        }
        .configurationDisplayName("Günlük plan")
        .description("Sınava kalan gün, bugünkü ilerleme ve günün kelimesi.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct AkademikKelimeWidgets: WidgetBundle {
    var body: some Widget {
        PlanWidget()
    }
}

import SwiftUI
import VocabCore

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var model = model
        Group {
            if let error = model.contentError {
                ContentUnavailableView("İçerik yüklenemedi", systemImage: "exclamationmark.triangle", description: Text(error))
            } else if !model.settings.onboardingDone {
                OnboardingView()
            } else {
                MainTabView()
            }
        }
        .onOpenURL { model.handle(url: $0) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.refreshDay()
                Task {
                    await model.purchases.refresh()
                    model.afterPurchasesChanged()
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            model.refreshDay()
        }
        .alert("iCloud kapalı", isPresented: $model.showICloudNotice) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("İlerlemen yalnızca bu cihazda saklanacak. Diğer cihazlarınla eşitlemek için Ayarlar’dan iCloud’u açabilirsin.")
        }
    }
}

struct MainTabView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.selectedTab) {
            TodayView()
                .tabItem { Label("Bugün", systemImage: "sun.max") }
                .tag(MainTab.today)
            WordListsView()
                .tabItem { Label("Kelimeler", systemImage: "text.book.closed") }
                .tag(MainTab.words)
            StatsView()
                .tabItem { Label("İlerleme", systemImage: "chart.bar") }
                .tag(MainTab.stats)
            SettingsView()
                .tabItem { Label("Ayarlar", systemImage: "gearshape") }
                .tag(MainTab.settings)
        }
        .sheet(item: $model.linkedWord) { word in
            NavigationStack {
                WordCardView(word: word)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Kapat") { model.linkedWord = nil }
                        }
                    }
            }
        }
    }
}

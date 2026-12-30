import ArchwayCore
import SwiftUI

@main
struct VerseArchwayApp: App {
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var phase

    init() {
        let bar = UINavigationBarAppearance()
        bar.configureWithTransparentBackground()
        // Without a color the words of a chapter mix with the title, even with the blur of iOS 26.
        bar.backgroundColor = UIColor(Look.page)
        bar.titleTextAttributes = [
            .font: UIFont(name: "Newsreader-SemiBold", size: 23) ?? .preferredFont(forTextStyle: .headline),
            .foregroundColor: UIColor(Look.ink),
        ]
        UINavigationBar.appearance().standardAppearance = bar
        UINavigationBar.appearance().scrollEdgeAppearance = bar
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(Look.accent)
                .task { await model.listenForPurchases() }
                .onChange(of: phase, initial: true) { _, new in
                    if new == .active { Task { await model.becameActive() } }
                    if new == .background { model.startNewVisit(); model.speaker.stop() }
                }
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Group {
            if model.choices.finishedWelcome { TodayView() } else { WelcomeView() }
        }
        .fullScreenCover(isPresented: $model.showsPlus, onDismiss: model.plusPageClosed) { PlusView() }
        .sheet(isPresented: $model.showsEnded) { EndedView() }
        .sheet(item: $model.wallpaper) { WallpaperView(verse: $0) }
    }
}

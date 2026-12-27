import ArchwayCore
import SwiftUI

@main
struct VerseArchwayApp: App {
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var phase
    @State private var hasStarted = false

    init() {
        let bar = UINavigationBarAppearance()
        bar.configureWithTransparentBackground()
        // iOS 26 blurs what scrolls under the title. Before that, the words of the page would mix with it.
        if #unavailable(iOS 26) { bar.backgroundColor = UIColor(Look.page) }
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
                    if new == .active, !hasStarted {
                        hasStarted = true
                        Task { await model.becameActive() }
                    }
                    if new == .background { model.startNewVisit() }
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
    }
}

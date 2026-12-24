import ArchwayCore
import StoreKit
import SwiftUI

enum Place: Hashable { case topics, styles, reminder, settings }

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var phase
    @Environment(\.requestReview) private var requestReview
    @State private var path: [Place] = []
    @State private var sharing = false

    var body: some View {
        NavigationStack(path: $path) {
            TimelineView(.everyMinute) { time in
                #if DEBUG
                TodayDoor(content: model.content(at: Debug.date ?? time.date), path: $path, sharing: $sharing)
                #else
                TodayDoor(content: model.content(at: time.date), path: $path, sharing: $sharing)
                #endif
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Place.self) { place in
                switch place {
                case .topics: TopicsView()
                case .styles: StylesView()
                case .reminder: ReminderView()
                case .settings: SettingsView()
                }
            }
        }
        .task(id: phase) {
            guard phase == .active, await model.shouldShowPlusOnce() else { return }
            // Time to read the verse first. If the user is busy by then, it waits for another day.
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, path.isEmpty, !sharing, !model.interrupted, !model.showsEnded else { return }
            model.openPlus()
        }
        .onChange(of: path) { if path.isEmpty { askForRating() } }
        .onChange(of: sharing) { if !sharing { askForRating() } }
        // Light clock and battery on the door, dark ones on the lilac pages.
        .preferredColorScheme(path.isEmpty ? .dark : .light)
    }
}

private extension TodayView {
    /// Back on the verse after picking or sharing something. Apple decides whether its request really shows.
    func askForRating() {
        Task {
            try? await Task.sleep(for: .seconds(1))
            guard path.isEmpty, !sharing, phase == .active, model.shouldAskForRating() else { return }
            requestReview()
        }
    }
}

private struct TodayDoor: View {
    @Environment(AppModel.self) private var model
    let content: VerseContent
    @Binding var path: [Place]
    @Binding var sharing: Bool

    var body: some View {
        let c = ArchColors.of(content.style)
        let choices = model.inForce
        GeometryReader { g in
            let w = g.size.width, step = w * 0.038, opening = w * 0.756, top: CGFloat = 19
            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    VerseBlock(content: content)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .padding(.top, top + step * 3 + opening * 0.3)
                        .padding(.bottom, 12)
                    VStack(spacing: 0) {
                        DoorRow(symbol: "text.alignleft", title: "Topics", value: choices.topic?.name ?? String(localized: "Daily verse"), ink: c.ink) { path = [.topics] }
                        DoorRow(symbol: "paintpalette", title: "Styles", value: choices.style.name, ink: c.ink) { path = [.styles] }
                        DoorRow(symbol: "bell", title: "Reminder", value: model.reminderIsOn ? ReminderView.time(choices.reminderMinutes) : String(localized: "Off"), ink: c.ink) { path = [.reminder] }
                    }
                    .padding(.bottom, 8)
                }
                .frame(width: opening - 40)
                HStack {
                    RoundButton(symbol: "slider.horizontal.3", label: "Settings") { path = [.settings] }
                    Spacer()
                    RoundButton(symbol: "square.and.arrow.up", label: "Share") { sharing = true }
                }
                .padding(.horizontal, 20)
            }
            .frame(width: w)
            .background {
                GeometryReader { full in
                    Arches(style: content.style, top: g.safeAreaInsets.top + top, step: step, opening: opening)
                        .frame(width: full.size.width, height: full.size.height)
                }
                .ignoresSafeArea()
            }
        }
        .sheet(isPresented: $sharing) { ShareView(content: content) }
    }
}

private struct VerseBlock: View {
    let content: VerseContent

    var body: some View {
        // Uses the largest size that fits, and scrolls only when even the smallest does not.
        ViewThatFits(in: .vertical) {
            verse(25)
            verse(22)
            verse(19)
            ScrollView { verse(19) }
        }
    }

    private func verse(_ size: CGFloat) -> some View {
        let c = ArchColors.of(content.style)
        return VStack(spacing: 14) {
            Text(content.full).font(.verse(size, relativeTo: .title2)).lineSpacing(size * 0.08).foregroundStyle(c.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(content.verse.ref).font(.ui(16, .semibold)).foregroundStyle(c.accent)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

private struct DoorRow: View {
    let symbol: String
    let title: LocalizedStringKey
    let value: String
    let ink: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.system(size: 18, weight: .medium)).frame(width: 24).accessibilityHidden(true)
                Text(title).font(.ui(17, .semibold))
                Spacer(minLength: 6)
                Text(value).font(.ui(15.5))
            }
            .lineLimit(1).minimumScaleFactor(0.7)
            // Larger than this, the words no longer fit inside the door.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .foregroundStyle(ink)
            .frame(minHeight: 52)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) { ink.opacity(0.22).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}

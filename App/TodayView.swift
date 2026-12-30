import ArchwayCore
import StoreKit
import SwiftUI

enum Place: Hashable { case topics, day, styles, reminder, favorites, settings, books, book(String), chapter(Passage) }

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
                TodayDoor(date: Debug.date ?? time.date, path: $path, sharing: $sharing)
                #else
                TodayDoor(date: time.date, path: $path, sharing: $sharing)
                #endif
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Place.self) { place in
                switch place {
                case .topics: TopicsView()
                case .day: DayView()
                case .books: BooksView()
                case .book(let id): if let book = Book.with(id: id) { ChaptersView(book: book) }
                case .chapter(let place): ChapterView(start: place)
                case .styles: StylesView()
                case .reminder: ReminderView()
                case .favorites: FavoritesView()
                case .settings: SettingsView()
                }
            }
        }
        .task(id: phase) {
            guard phase == .active, await model.shouldShowPlusOnce() else { return }
            // Time to read the verse first. If the user is busy by then, it waits for another day.
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, path.isEmpty, !sharing, model.wallpaper == nil, !model.interrupted, !model.showsEnded else { return }
            model.openPlus()
        }
        .onChange(of: model.reading) {
            guard let place = model.reading else { return }
            model.reading = nil
            // Back leads to the verse, or to the favorites it was opened from.
            path.append(.chapter(place))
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
            guard path.isEmpty, !sharing, model.wallpaper == nil, phase == .active, model.shouldAskForRating() else { return }
            requestReview()
        }
    }
}

private struct TodayDoor: View {
    @Environment(AppModel.self) private var model
    let date: Date
    @Binding var path: [Place]
    @Binding var sharing: Bool

    var body: some View {
        let content = model.content(at: date)
        let c = ArchColors.of(content.style)
        let choices = model.inForce
        GeometryReader { g in
            // Room for the verse on a small iPhone.
            let row: CGFloat = g.size.height < 700 ? 46 : 52
            let w = g.size.width, step = w * 0.038, opening = w * 0.756, top: CGFloat = 19
            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    VerseBlock(content: content, scale: w > 600 ? 1.6 : 1) { model.tapVerse(at: date) }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .padding(.top, top + step * 3 + opening * 0.3)
                        .padding(.bottom, 12)
                    VStack(spacing: 0) {
                        DoorRow(symbol: "text.alignleft", title: "Topics", value: topicName(choices), ink: c.ink, height: row) { path = [.topics] }
                        DoorRow(symbol: "paintpalette", title: "Styles", value: styleName(content, choices), ink: c.ink, height: row) { path = [.styles] }
                        DoorRow(symbol: "bell", title: "Reminder", value: model.reminderIsOn ? ReminderView.time(choices.reminderOn ? choices.reminderMinutes : choices.nightReminderMinutes) : String(localized: "Off"),
                                ink: c.ink, height: row) { path = [.reminder] }
                        DoorRow(symbol: "book", title: "Read the Bible", value: LastRead.place?.title ?? "", ink: c.ink, height: row) { path = [.books] + (LastRead.place.map { [.chapter($0)] } ?? []) }
                        let saved = model.savedVerses.count
                        if saved > 0 {
                            DoorRow(symbol: "heart", title: "Favorites", value: saved.formatted(), ink: c.ink, height: row) { path = [.favorites] }
                        }
                    }
                    .padding(.bottom, 8)
                }
                .frame(width: opening - 40)
                HStack {
                    RoundButton(symbol: "slider.horizontal.3", label: "Settings") { path = [.settings] }.clearOfWindowButtons()
                    Spacer()
                    RoundButton(symbol: "square.and.arrow.up", label: "Share") { sharing = true }
                }
                .padding(.horizontal, 20)
                // The iPhone Duo has no clock above the page.
                .padding(.top, g.safeAreaInsets.top < 10 ? 12 : 0)
            }
            .frame(width: w)
            .background {
                GeometryReader { full in
                    Arches(style: content.style, top: g.safeAreaInsets.top + top, step: step, opening: opening,
                           // The iPhone Duo keeps one side free, so the middle of the page is not the middle of the screen.
                           centerX: g.safeAreaInsets.leading + w / 2, photo: OwnPhoto.image(content.photo, .screen))
                        .frame(width: full.size.width, height: full.size.height)
                }
                .ignoresSafeArea()
            }
        }
        .sheet(isPresented: $sharing) { ShareView(content: content.withAllWords) }
    }

    private func styleName(_ content: VerseContent, _ choices: Choices) -> String {
        if content.photo != nil { return String(localized: "Your photo") }
        return choices.followsDay && choices.dayLight && choices.keptVerse == nil ? String(localized: "Your day") : content.style.name
    }

    private func topicName(_ choices: Choices) -> String {
        if choices.keptVerse != nil { return choices.learningSince == nil ? String(localized: "One verse") : String(localized: "By heart") }
        if choices.followsDay { return String(localized: "Your day") }
        return choices.topic?.name ?? String(localized: "Daily verse")
    }
}

private struct VerseBlock: View {
    let content: VerseContent
    /// Larger on an iPad, where the door is twice as wide.
    let scale: CGFloat
    let swap: () -> Void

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
        return VStack(spacing: 4) {
            VStack(spacing: 14) {
                Text(content.full).font(.verse(size * scale, relativeTo: .title2)).lineSpacing(size * scale * 0.08).foregroundStyle(c.ink)
                    .fixedSize(horizontal: false, vertical: true).accessibilityLabel(content.spokenFull)
                Text(content.verse.ref).font(.ui(16 * min(scale, 1.25), .semibold)).foregroundStyle(c.accent)
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: 2) {
                Button(action: swap) {
                    Label(content.tapName, systemImage: content.tapSymbol)
                        .font(.ui(15, .semibold)).lineLimit(1).minimumScaleFactor(0.6)
                        // Larger than this, the name is cut off beside the heart.
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .foregroundStyle(c.ink)
                        .padding(.horizontal, 12).frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint(content.isLearning ? "Shows or hides the words" : "Shows this verse in the other Bible")
                HeartButton(verse: content.verse, color: c.ink)
                VerseMenu(content: content, color: c.ink)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

private struct DoorRow: View {
    let symbol: String
    let title: LocalizedStringKey
    let value: String
    let ink: Color
    var height: CGFloat = 52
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
            .frame(minHeight: height)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) { ink.opacity(0.22).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}

import ArchwayCore
import SwiftUI
import WidgetKit

struct VerseEntry: TimelineEntry {
    let date: Date
    let content: VerseContent
}

struct VerseProvider: TimelineProvider {
    private func entry(at date: Date, _ choices: Choices) -> VerseEntry {
        VerseEntry(date: date, content: VerseContent(verse: VerseLibrary.shared.verse(at: date, choices: choices),
                                                     bible: choices.bible(at: date, otherUntil: AppGroup.store.otherBibleUntil), style: choices.style))
    }

    func placeholder(in context: Context) -> VerseEntry { entry(at: .now, Choices()) }

    func getSnapshot(in context: Context, completion: @escaping (VerseEntry) -> Void) {
        completion(entry(at: .now, AppGroup.store.choices.inForce(AppGroup.store.plus)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VerseEntry>) -> Void) {
        Task {
            // Check Plus here too, so a plan that ran out is noticed even if the app is never opened.
            // Only the app saves the result, because it also shows the "Plus has ended" message.
            let choices = AppGroup.store.choices.inForce(await PlusProduct.currentState())
            let count = choices.topic != nil && choices.everyThreeHours ? 17 : 4
            // The later entries are spares. Asking again at every change keeps the widget right after
            // a flight to another time zone.
            let dates = VerseLibrary.shared.changes(from: .now, count: count, choices: choices)
            completion(Timeline(entries: dates.map { entry(at: $0, choices) }, policy: .after(dates[1])))
        }
    }
}

struct VerseWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    let entry: VerseEntry

    var body: some View {
        switch family {
        case .systemSmall:
            DoorVerse(content: entry.content, large: false, fullColor: mode == .fullColor, tappable: true)
        case .systemLarge:
            DoorVerse(content: entry.content, large: true, fullColor: mode == .fullColor, tappable: true)
        case .accessoryRectangular:
            LockVerse(content: entry.content)
        case .accessoryInline:
            ViewThatFits {
                Text("\(entry.content.short) \(entry.content.verse.ref)")
                Text(entry.content.short)
                Text(entry.content.verse.ref)
            }
        default:
            MediumVerse(content: entry.content, fullColor: mode == .fullColor, tappable: true)
        }
    }
}

struct VerseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "verse", provider: VerseProvider()) { entry in
            VerseWidgetView(entry: entry)
                .containerBackground(ArchColors.of(entry.content.style).walls[0], for: .widget)
        }
        .configurationDisplayName("Verse Archway")
        .description("A new Bible verse every day")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

@main
struct VerseWidgets: WidgetBundle {
    var body: some Widget { VerseWidget() }
}

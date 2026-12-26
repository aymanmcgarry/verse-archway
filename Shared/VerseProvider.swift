import ArchwayCore
import Foundation
import WidgetKit

struct VerseEntry: TimelineEntry {
    let date: Date
    let content: VerseContent
}

/// Decides what the widgets show. It lives here, not with the widgets, so the tests can reach it.
struct VerseProvider: TimelineProvider {
    var store = AppGroup.store

    private func entry(at date: Date, _ choices: Choices) -> VerseEntry {
        VerseEntry(date: date, content: VerseContent(verse: VerseLibrary.shared.verse(at: date, choices: choices),
                                                     bible: choices.bible(at: date, otherUntil: store.otherBibleUntil), style: choices.style))
    }

    func placeholder(in context: Context) -> VerseEntry { entry(at: .now, Choices()) }

    func getSnapshot(in context: Context, completion: @escaping (VerseEntry) -> Void) { completion(snapshot()) }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VerseEntry>) -> Void) {
        Task {
            // Check Plus here too, so a plan that ran out is noticed even if the app is never opened.
            // Only the app saves the result, because it also shows the "Plus has ended" message.
            let entries = self.entries(plus: await PlusProduct.currentState())
            // The later entries are spares. Asking again at every change keeps the widget right after
            // a flight to another time zone.
            completion(Timeline(entries: entries, policy: .after(entries[1].date)))
        }
    }

    /// The picture in the list of widgets.
    func snapshot() -> VerseEntry { entry(at: .now, store.choices.inForce(store.plus)) }

    func entries(plus: PlusState) -> [VerseEntry] {
        let choices = store.choices.inForce(plus)
        let count = choices.topic != nil && choices.everyThreeHours ? 17 : 4
        return VerseLibrary.shared.changes(from: .now, count: count, choices: choices).map { entry(at: $0, choices) }
    }
}

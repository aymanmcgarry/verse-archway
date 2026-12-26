import ArchwayCore
import SwiftUI
import WidgetKit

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

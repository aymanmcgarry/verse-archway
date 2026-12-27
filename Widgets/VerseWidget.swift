import ArchwayCore
import SwiftUI
import WidgetKit

struct VerseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "verse", provider: VerseProvider()) { entry in
            VerseWidgetView(entry: entry)
                .containerBackground(WidgetDrawing.wall(entry), for: .widget)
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

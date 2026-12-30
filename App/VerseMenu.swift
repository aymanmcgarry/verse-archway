import ArchwayCore
import SwiftUI

/// Everything else that can be done with a verse, behind one button.
struct VerseMenu: View {
    @Environment(AppModel.self) private var model
    let content: VerseContent
    let color: Color

    var body: some View {
        let verse = content.verse, kept = model.inForce.keptVerse == verse.id, learning = kept && model.inForce.learningSince != nil
        Menu {
            Button { if model.speaker.isSpeaking { model.speaker.stop() } else { model.speaker.read(content) } } label: {
                Label(model.speaker.isSpeaking ? "Stop reading" : "Read aloud", systemImage: model.speaker.isSpeaking ? "stop.fill" : "speaker.wave.2")
            }
            if let place = Passage(verse) {
                Button { model.reading = place } label: { Label("Read the whole chapter", systemImage: "book") }
            }
            Button { model.wallpaper = verse } label: { Label("Make a wallpaper", systemImage: "photo.on.rectangle") }
            Divider()
            if kept {
                Button { model.stopKeeping() } label: { Label("Stop keeping this verse", systemImage: "pin.slash") }
            } else {
                Button { model.pick(.keep(verse)) } label: { Label("Keep on the widget", systemImage: model.plus.isActive ? "pin" : "lock") }
            }
            if learning {
                Button { model.pick(.keep(verse)) } label: { Label("Show every word again", systemImage: "eye") }
            } else {
                Button { model.pick(.learn(verse)) } label: { Label("Learn by heart", systemImage: model.plus.isActive ? "brain" : "lock") }
            }
        } label: {
            Image(systemName: "ellipsis.circle").font(.system(size: 20, weight: .semibold)).foregroundStyle(color)
                .frame(width: 44, height: 44).contentShape(.rect)
        }
        // The menu opens dark over this page, where the app's violet is hard to see.
        .tint(.white)
        .accessibilityLabel("More for this verse")
    }
}

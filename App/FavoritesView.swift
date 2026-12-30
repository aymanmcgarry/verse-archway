import ArchwayCore
import SwiftUI

/// Saves the verse, or takes it out again.
struct HeartButton: View {
    @Environment(AppModel.self) private var model
    let verse: Verse
    let color: Color

    var body: some View {
        let saved = model.favorites.contains(verse)
        Button { model.favorites.toggle(verse) } label: {
            Image(systemName: saved ? "heart.fill" : "heart").font(.system(size: 20, weight: .semibold))
                .foregroundStyle(color).frame(width: 44, height: 44).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(saved ? "Remove from favorites" : "Save to favorites")
        .sensoryFeedback(.selection, trigger: saved)
    }
}

struct FavoritesView: View {
    @Environment(AppModel.self) private var model
    /// What was saved when the page opened. A verse taken out by mistake stays here until the page closes.
    @State private var shown: [Verse] = []
    @State private var sharing: Verse?

    var body: some View {
        let bible = model.choices.bible
        Page(title: "Favorites") {
            LazyVStack(spacing: 13) {
                ForEach(shown) { verse in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verse.text(bible)).font(.verse(20)).foregroundStyle(Look.ink)
                        HStack(spacing: 0) {
                            Text(verse.ref).font(.ui(15.5, .semibold)).foregroundStyle(Look.accent)
                            Spacer(minLength: 8)
                            Button { sharing = verse } label: {
                                Image(systemName: "square.and.arrow.up").font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(Look.accent).frame(width: 44, height: 44).contentShape(.rect)
                            }
                            .buttonStyle(.plain).accessibilityLabel("Share \(verse.ref)")
                            HeartButton(verse: verse, color: Look.accent)
                            VerseMenu(content: model.content(of: verse), color: Look.accent)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 18).padding(.trailing, 8).padding(.top, 16).padding(.bottom, 6)
                    .background(.white, in: .rect(cornerRadius: 22))
                }
            }
            Note("Saved on this iPhone only.")
        } footer: {
            if !model.savedVerses.isEmpty {
                ShareLink(item: model.favorites.text(bible, name: bible.name)) { Text("Send all as text") }.buttonStyle(MainButton())
            }
        }
        .onAppear { if shown.isEmpty { shown = model.savedVerses } }
        .sheet(item: $sharing) { ShareView(content: model.content(of: $0)) }
    }
}

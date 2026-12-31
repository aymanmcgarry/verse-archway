import ArchwayCore
import SwiftUI

extension Scripture {
    static let app = Scripture(folder: Bundle.main.bundleURL.appendingPathComponent("BibleText"))

    /// Away from the main thread, because it reads the whole Bible.
    nonisolated static func find(_ words: String, _ bible: Bible) async -> Found { app.search(words, bible, limit: 100) }
}

/// The chapter that was open last. Only the app needs it.
enum LastRead {
    static var place: Passage? {
        get { UserDefaults.standard.data(forKey: "lastRead").flatMap { try? JSONDecoder().decode(Passage.self, from: $0) } }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: "lastRead") }
    }
}

/// Every book, and a search through all of them.
struct BooksView: View {
    @Environment(AppModel.self) private var model
    @State private var words = ""
    @State private var found: Scripture.Found?

    var body: some View {
        let typed = words.trimmingCharacters(in: .whitespaces)
        Page(title: "Bible") {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(Look.quiet).accessibilityHidden(true)
                TextField("", text: $words, prompt: Text("Words, or a place like John 3:16").foregroundStyle(Look.quiet)).font(.ui(17)).foregroundStyle(Look.ink)
                    .autocorrectionDisabled().submitLabel(.search).accessibilityLabel("Words, or a place like John 3:16")
                if !words.isEmpty {
                    Button { words = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Look.quiet).frame(width: 44, height: 44) }
                        .accessibilityLabel("Clear")
                }
            }
            .padding(.leading, 16).padding(.trailing, words.isEmpty ? 16 : 4).frame(minHeight: 52)
            .background(.white, in: .rect(cornerRadius: 22))
            if let place = Scripture.place(typed) {
                CardGroup { NavigationLink(value: Place.chapter(place)) { BookRow(title: place.title, last: true) } }
            }
            if typed.count < 2 {
                books("Old Testament", Book.oldTestament)
                books("New Testament", Book.newTestament)
            } else if let found {
                if found.lines.isEmpty {
                    if Scripture.place(typed) == nil { Note("Nothing found in the \(model.choices.bible.name).") }
                } else {
                    Note(found.lines.count == 100 ? "The first 100 verses in the \(found.bible.name)" : "\(found.lines.count) in the \(found.bible.name)")
                    ForEach(found.lines) { line in
                        NavigationLink(value: Place.chapter(line.place)) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(line.text).font(.verse(18)).foregroundStyle(Look.ink).multilineTextAlignment(.leading)
                                Text(line.place.title).font(.ui(15, .semibold)).foregroundStyle(Look.accent)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16).background(.white, in: .rect(cornerRadius: 18))
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .scrollDismissesKeyboard(.immediately)
        .task(id: typed) {
            guard typed.count >= 2 else { return found = nil }
            // Waits until the typing pauses.
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            let answer = await Scripture.find(typed, model.choices.bible)
            if !Task.isCancelled { found = answer }
        }
    }

    private func books(_ title: LocalizedStringKey, _ books: [Book]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.ui(17, .bold)).foregroundStyle(Look.ink).padding(.leading, 6).accessibilityAddTraits(.isHeader)
            CardGroup {
                ForEach(books) { book in
                    // A book of one chapter opens at once.
                    NavigationLink(value: book.chapters == 1 ? Place.chapter(Passage(book: book.id, chapter: 1)) : Place.book(book.id)) {
                        BookRow(title: book.name, last: book == books.last)
                    }
                }
            }
        }
    }
}

private struct BookRow: View {
    let title: String
    let last: Bool

    var body: some View {
        // Long names, such as Deuteronomy, shrink instead of breaking in the middle.
        Row(title: LocalizedStringKey(title), last: last).lineLimit(1).minimumScaleFactor(0.6)
    }
}

struct ChaptersView: View {
    let book: Book

    var body: some View {
        Page(title: LocalizedStringKey(book.name)) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 58), spacing: 10)], spacing: 10) {
                ForEach(1...book.chapters, id: \.self) { chapter in
                    NavigationLink(value: Place.chapter(Passage(book: book.id, chapter: chapter))) {
                        Text(chapter.formatted()).font(.ui(18, .semibold)).foregroundStyle(Look.ink).lineLimit(1).minimumScaleFactor(0.6)
                            .frame(maxWidth: .infinity, minHeight: 54).background(.white, in: .rect(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Chapter \(chapter)")
                }
            }
        }
    }
}

struct ChapterView: View {
    @Environment(AppModel.self) private var model
    let start: Passage
    @State private var moved: Passage?
    @State private var other = false
    @State private var lines: [Scripture.Line] = []

    private struct Shown: Equatable { let place: Passage, bible: Bible }

    var body: some View {
        let place = moved ?? start, bible = other ? model.choices.bible.other : model.choices.bible
        ScrollViewReader { scroll in
            Page(title: LocalizedStringKey(Passage(book: place.book, chapter: place.chapter).title)) {
                VStack(alignment: .leading, spacing: 11) {
                    ForEach(lines) { line in
                        let isWanted = line.place.verse == place.verse
                        (Text(verbatim: "\(line.place.verse ?? 0)  ").font(.ui(13, .bold)).foregroundStyle(Look.accent) + Text(verbatim: line.text).font(.verse(20)).foregroundStyle(Look.ink))
                            .lineSpacing(3).textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10).padding(.vertical, isWanted ? 8 : 0)
                            .background(isWanted ? Color(hex: 0xFFF0C9) : .clear, in: .rect(cornerRadius: 12))
                            .id(line.place.verse ?? 0)
                    }
                }
                .padding(.vertical, 18).padding(.horizontal, 8)
                .background(.white, in: .rect(cornerRadius: 22))
                .id("top")
            } footer: {
                HStack(spacing: 8) {
                    arrow("chevron.left", "Previous chapter", to: place.previous)
                    Button { other.toggle() } label: {
                        Label(bible.other.tapName, systemImage: "arrow.left.arrow.right").font(.ui(16, .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                            .foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 50).padding(.horizontal, 12)
                            .background(Look.accent, in: .capsule).contentShape(.capsule)
                    }
                    .accessibilityHint("Shows this chapter in the other Bible")
                    arrow("chevron.right", "Next chapter", to: place.next)
                }
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .buttonStyle(.plain)
            }
            .task(id: Shown(place: place, bible: bible)) {
                lines = Scripture.app.chapter(place, bible)
                LastRead.place = Passage(book: place.book, chapter: place.chapter)
                guard let verse = place.verse, verse > 1 else { return }
                // The page has to be drawn before it can move.
                try? await Task.sleep(for: .milliseconds(120))
                scroll.scrollTo(verse, anchor: .center)
            }
            .onChange(of: moved) { scroll.scrollTo("top", anchor: .top) }
        }
    }

    private func arrow(_ symbol: String, _ name: LocalizedStringKey, to place: Passage?) -> some View {
        Button { moved = place } label: {
            Image(systemName: symbol).font(.system(size: 18, weight: .bold)).foregroundStyle(Look.accent)
                .frame(width: 56, height: 50).background(.white, in: .capsule).contentShape(.capsule)
        }
        .disabled(place == nil).opacity(place == nil ? 0.35 : 1)
        .accessibilityLabel(name)
    }
}

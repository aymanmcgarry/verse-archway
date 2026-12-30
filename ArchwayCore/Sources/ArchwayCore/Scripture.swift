import Foundation

/// One of the 66 books of the Bible.
public struct Book: Hashable, Identifiable, Sendable {
    /// The code in a verse's id, and the name of the book's file.
    public let id: String
    public let name: String
    public let chapters: Int
    /// 0 is Genesis.
    public let number: Int

    /// Before a chapter: one psalm, not one "Psalms".
    public var chapterName: String { id == "PSA" ? "Psalm" : name }

    public static let all: [Book] = list.enumerated().map { Book(id: $1.0, name: $1.1, chapters: $1.2, number: $0) }
    public static let oldTestament = Array(all.prefix(39)), newTestament = Array(all.suffix(27))

    public static func with(id: String) -> Book? { all.first { $0.id == id } }

    private static let list: [(String, String, Int)] = [
        ("GEN", "Genesis", 50),
        ("EXO", "Exodus", 40),
        ("LEV", "Leviticus", 27),
        ("NUM", "Numbers", 36),
        ("DEU", "Deuteronomy", 34),
        ("JOS", "Joshua", 24),
        ("JDG", "Judges", 21),
        ("RUT", "Ruth", 4),
        ("1SA", "1 Samuel", 31),
        ("2SA", "2 Samuel", 24),
        ("1KI", "1 Kings", 22),
        ("2KI", "2 Kings", 25),
        ("1CH", "1 Chronicles", 29),
        ("2CH", "2 Chronicles", 36),
        ("EZR", "Ezra", 10),
        ("NEH", "Nehemiah", 13),
        ("EST", "Esther", 10),
        ("JOB", "Job", 42),
        ("PSA", "Psalms", 150),
        ("PRO", "Proverbs", 31),
        ("ECC", "Ecclesiastes", 12),
        ("SNG", "Song of Solomon", 8),
        ("ISA", "Isaiah", 66),
        ("JER", "Jeremiah", 52),
        ("LAM", "Lamentations", 5),
        ("EZK", "Ezekiel", 48),
        ("DAN", "Daniel", 12),
        ("HOS", "Hosea", 14),
        ("JOL", "Joel", 3),
        ("AMO", "Amos", 9),
        ("OBA", "Obadiah", 1),
        ("JON", "Jonah", 4),
        ("MIC", "Micah", 7),
        ("NAM", "Nahum", 3),
        ("HAB", "Habakkuk", 3),
        ("ZEP", "Zephaniah", 3),
        ("HAG", "Haggai", 2),
        ("ZEC", "Zechariah", 14),
        ("MAL", "Malachi", 4),
        ("MAT", "Matthew", 28),
        ("MRK", "Mark", 16),
        ("LUK", "Luke", 24),
        ("JHN", "John", 21),
        ("ACT", "Acts", 28),
        ("ROM", "Romans", 16),
        ("1CO", "1 Corinthians", 16),
        ("2CO", "2 Corinthians", 13),
        ("GAL", "Galatians", 6),
        ("EPH", "Ephesians", 6),
        ("PHP", "Philippians", 4),
        ("COL", "Colossians", 4),
        ("1TH", "1 Thessalonians", 5),
        ("2TH", "2 Thessalonians", 3),
        ("1TI", "1 Timothy", 6),
        ("2TI", "2 Timothy", 4),
        ("TIT", "Titus", 3),
        ("PHM", "Philemon", 1),
        ("HEB", "Hebrews", 13),
        ("JAS", "James", 5),
        ("1PE", "1 Peter", 5),
        ("2PE", "2 Peter", 3),
        ("1JN", "1 John", 5),
        ("2JN", "2 John", 1),
        ("3JN", "3 John", 1),
        ("JUD", "Jude", 1),
        ("REV", "Revelation", 22),
    ]
}

/// A chapter, and maybe one verse in it.
public struct Passage: Hashable, Codable, Sendable {
    public let book: String
    public let chapter: Int
    public let verse: Int?

    public init(book: String, chapter: Int, verse: Int? = nil) { self.book = book; self.chapter = chapter; self.verse = verse }

    /// Where a verse of the widget stands. Its id looks like "PSA 23:1" or "PHP 4:6-7".
    public init?(_ verse: Verse) {
        let parts = verse.id.split(whereSeparator: { " :-".contains($0) })
        guard parts.count >= 3, let book = Book.with(id: String(parts[0])), let chapter = Int(parts[1]), let number = Int(parts[2]) else { return nil }
        self.init(book: book.id, chapter: chapter, verse: number)
    }

    public var title: String { "\(Book.with(id: book)?.chapterName ?? book) \(chapter)" + (verse.map { ":\($0)" } ?? "") }

    /// The next chapter goes on into the next book. `nil` after the last one.
    public var next: Passage? {
        guard let b = Book.with(id: book) else { return nil }
        if chapter < b.chapters { return Passage(book: book, chapter: chapter + 1) }
        return b.number + 1 < Book.all.count ? Passage(book: Book.all[b.number + 1].id, chapter: 1) : nil
    }

    public var previous: Passage? {
        guard let b = Book.with(id: book) else { return nil }
        if chapter > 1 { return Passage(book: book, chapter: chapter - 1) }
        return b.number > 0 ? Passage(book: Book.all[b.number - 1].id, chapter: Book.all[b.number - 1].chapters) : nil
    }
}

/// The whole Bible, read from files inside the app, one for each book.
public struct Scripture: Sendable {
    public struct Line: Hashable, Identifiable, Sendable {
        public let place: Passage
        public let text: String
        public var id: Passage { place }
    }

    private let folder: URL

    /// `folder` holds "kjv" and "web".
    public init(folder: URL) { self.folder = folder }

    /// Every verse of a book, in order. Empty if the file is missing.
    public func lines(_ book: String, _ bible: Bible) -> [Line] {
        let file = folder.appendingPathComponent(bible == .kingJames ? "kjv" : "web").appendingPathComponent("\(book).txt")
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").compactMap { line in
            guard let space = line.firstIndex(of: " "), let colon = line.firstIndex(of: ":"), colon < space,
                  let chapter = Int(line[..<colon]), let verse = Int(line[line.index(after: colon)..<space]) else { return nil }
            return Line(place: Passage(book: book, chapter: chapter, verse: verse), text: String(line[line.index(after: space)...]))
        }
    }

    public func chapter(_ place: Passage, _ bible: Bible) -> [Line] { lines(place.book, bible).filter { $0.place.chapter == place.chapter } }

    /// Verses with these words, in the order of the Bible. Stops when the task is cancelled.
    public func search(_ words: String, _ bible: Bible, limit: Int) -> [Line] {
        let wanted = words.replacingOccurrences(of: "'", with: "’").trimmingCharacters(in: .whitespacesAndNewlines)
        guard wanted.count >= 2 else { return [] }
        var found: [Line] = []
        for book in Book.all {
            for line in lines(book.id, bible) where line.text.range(of: wanted, options: [.caseInsensitive, .diacriticInsensitive]) != nil {
                found.append(line)
                if found.count == limit { return found }
            }
            if Task.isCancelled { return [] }
        }
        return found
    }

    /// Reads what someone typed as a place, such as "John 3:16", "ps 23" or "1 cor 13".
    public static func place(_ typed: String) -> Passage? {
        let text = typed.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard let match = text.range(of: #"\s*\d+(\s*[:.]\s*\d+)?$"#, options: .regularExpression) else { return nil }
        let name = text[..<match.lowerBound].filter { $0.isLetter || $0.isNumber }
        let numbers = text[match].split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        guard name.contains(where: \.isLetter), name.count >= 2,
              let book = Book.all.first(where: { b in
                  let full = b.name.lowercased().filter { $0.isLetter || $0.isNumber }
                  return full.hasPrefix(name) || b.id.lowercased() == name || (b.id == "SNG" && "songofsongs".hasPrefix(name))
              }), let chapter = numbers.first, (1...book.chapters).contains(chapter) else { return nil }
        return Passage(book: book.id, chapter: chapter, verse: numbers.count > 1 ? numbers[1] : nil)
    }
}

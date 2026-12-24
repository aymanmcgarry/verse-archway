/// The verses someone saved with the heart, newest first. Kept on the phone only.
public struct Favorites: Codable, Equatable, Sendable {
    /// The shape of the saved data, as in `Choices`.
    public static let currentVersion = 1
    public private(set) var version = Favorites.currentVersion
    /// Verse ids. One this version of the app doesn't know stays saved and is not shown.
    public private(set) var ids: [String] = []

    public init() {}

    public func contains(_ verse: Verse) -> Bool { ids.contains(verse.id) }

    public mutating func toggle(_ verse: Verse) {
        if contains(verse) { ids.removeAll { $0 == verse.id } } else { ids.insert(verse.id, at: 0) }
    }

    /// All of them as plain text, to keep or send.
    public func text(_ bible: Bible, name: String) -> String {
        VerseLibrary.shared.verses(ids).map { "\($0.text(bible))\n\($0.ref) (\(name))" }.joined(separator: "\n\n")
    }
}

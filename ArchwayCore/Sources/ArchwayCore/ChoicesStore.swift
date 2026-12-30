import Foundation

/// Reads and writes the shared settings. The app writes; the widgets only read, except for `swapBible`.
public struct ChoicesStore {
    private let defaults: UserDefaults
    private static let choicesKey = "choices"
    private static let plusKey = "plus"
    private static let sawPlusPageKey = "sawPlusPage"
    private static let firstDayKey = "firstDay"
    private static let askedForRatingKey = "askedForRating"
    private static let favoritesKey = "favorites"
    private static let otherBibleUntilKey = "otherBibleUntil"
    private static let showsWordsUntilKey = "showsWordsUntil"
    private static let owesEndedMessageKey = "owesEndedMessage"

    public init(defaults: UserDefaults) { self.defaults = defaults }

    public var choices: Choices {
        get {
            guard let data = defaults.data(forKey: Self.choicesKey),
                  let c = try? JSONDecoder().decode(Choices.self, from: data) else { return Choices() }
            return c
        }
        nonmutating set { defaults.set(try? JSONEncoder().encode(newValue), forKey: Self.choicesKey) }
    }

    public var favorites: Favorites {
        get { defaults.data(forKey: Self.favoritesKey).flatMap { try? JSONDecoder().decode(Favorites.self, from: $0) } ?? Favorites() }
        nonmutating set { defaults.set(try? JSONEncoder().encode(newValue), forKey: Self.favoritesKey) }
    }

    public var plus: PlusState {
        get { defaults.string(forKey: Self.plusKey).flatMap(PlusState.init) ?? .none }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.plusKey) }
    }

    /// The Plus page opens by itself only while this is false, so at most once.
    public var sawPlusPage: Bool {
        get { defaults.bool(forKey: Self.sawPlusPageKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.sawPlusPageKey) }
    }

    /// True from the moment Plus ended until the user has read so.
    public var owesEndedMessage: Bool {
        get { defaults.bool(forKey: Self.owesEndedMessageKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.owesEndedMessageKey) }
    }

    /// When the welcome was finished.
    public var firstDay: Date? {
        get { defaults.object(forKey: Self.firstDayKey) as? Date }
        nonmutating set { defaults.set(newValue, forKey: Self.firstDayKey) }
    }

    public var askedForRating: Date? {
        get { defaults.object(forKey: Self.askedForRatingKey) as? Date }
        nonmutating set { defaults.set(newValue, forKey: Self.askedForRatingKey) }
    }

    /// Until this moment the verse shows in the Bible the user did not choose.
    public var otherBibleUntil: Date? {
        get { defaults.object(forKey: Self.otherBibleUntilKey) as? Date }
        nonmutating set { defaults.set(newValue, forKey: Self.otherBibleUntilKey) }
    }

    /// Until this moment the hidden words of the verse being learned are shown.
    public var showsWordsUntil: Date? {
        get { defaults.object(forKey: Self.showsWordsUntilKey) as? Date }
        nonmutating set { defaults.set(newValue, forKey: Self.showsWordsUntilKey) }
    }

    /// A tap on the verse in a widget. Shows the hidden words of a verse being learned, for a minute. Any other verse turns to the other Bible.
    public func tapVerse(at date: Date, plus now: PlusState, calendar: Calendar = .current) {
        if choices.inForce(now).hiding(at: date, calendar: calendar) > 0 { showOrHideWords(at: date) } else { swapBible(at: date, plus: now, calendar: calendar) }
    }

    public func showOrHideWords(at date: Date) {
        if let until = showsWordsUntil, date < until { showsWordsUntil = nil } else { showsWordsUntil = date.addingTimeInterval(ByHeart.look) }
    }

    /// A tap on the verse. Shows the same verse in the other Bible, or goes back. The next verse is in the chosen Bible again.
    /// A widget passes what the iPhone says about Plus now, because the saved answer is old when a plan ended while the app was closed.
    public func swapBible(at date: Date, plus now: PlusState? = nil, calendar: Calendar = .current) {
        if let until = otherBibleUntil, date < until {
            otherBibleUntil = nil
        } else {
            otherBibleUntil = VerseLibrary.shared.nextChange(after: date, choices: choices.inForce(now ?? plus), calendar: calendar)
        }
    }
}

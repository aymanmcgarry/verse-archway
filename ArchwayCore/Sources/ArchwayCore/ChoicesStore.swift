import Foundation

/// Reads and writes the shared settings. The app writes; the widgets only read.
public struct ChoicesStore {
    private let defaults: UserDefaults
    private static let choicesKey = "choices"
    private static let plusKey = "plus"
    private static let sawPlusPageKey = "sawPlusPage"
    private static let firstDayKey = "firstDay"
    private static let askedForRatingKey = "askedForRating"

    public init(defaults: UserDefaults) { self.defaults = defaults }

    public var choices: Choices {
        get {
            guard let data = defaults.data(forKey: Self.choicesKey),
                  let c = try? JSONDecoder().decode(Choices.self, from: data) else { return Choices() }
            return c
        }
        nonmutating set { defaults.set(try? JSONEncoder().encode(newValue), forKey: Self.choicesKey) }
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

    /// When the welcome was finished.
    public var firstDay: Date? {
        get { defaults.object(forKey: Self.firstDayKey) as? Date }
        nonmutating set { defaults.set(newValue, forKey: Self.firstDayKey) }
    }

    public var askedForRating: Date? {
        get { defaults.object(forKey: Self.askedForRatingKey) as? Date }
        nonmutating set { defaults.set(newValue, forKey: Self.askedForRatingKey) }
    }
}

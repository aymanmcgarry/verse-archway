import Foundation

/// Reads and writes the shared settings. The app writes; the widgets only read.
public struct ChoicesStore {
    private let defaults: UserDefaults
    private static let choicesKey = "choices"
    private static let plusKey = "plus"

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
}

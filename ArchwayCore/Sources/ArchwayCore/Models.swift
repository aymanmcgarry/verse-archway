import Foundation

public enum Bible: String, CaseIterable, Codable, Sendable {
    case kingJames
    case worldEnglish

    public var name: String {
        switch self {
        case .kingJames: "King James"
        case .worldEnglish: "World English Bible"
        }
    }

    public var note: String {
        switch self {
        case .kingJames: "The classic words"
        case .worldEnglish: "The same verses in today’s English"
        }
    }
}

public struct Verse: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let ref: String
    let kjv: String
    let kjvShort: String
    let web: String
    let webShort: String

    /// The whole verse.
    public func text(_ bible: Bible) -> String { bible == .kingJames ? kjv : web }

    /// A part of the verse, in the Bible's exact words, that fits a small widget.
    public func short(_ bible: Bible) -> String { bible == .kingJames ? kjvShort : webShort }
}

public enum Topic: String, CaseIterable, Codable, Identifiable, Sendable {
    case peace = "Peace"
    case strength = "Strength"
    case hope = "Hope"
    case grief = "Grief"
    case thanks = "Thanks"
    case fear = "Fear"
    case love = "Love"
    case forgiveness = "Forgiveness"
    // One more each month. See `Addition`.
    case prayer = "Prayer"
    case wisdom = "Wisdom"
    case easter = "Easter"
    case creation = "Creation"
    case family = "Family"
    case joy = "Joy"

    public var id: String { rawValue }

    public var style: ArchStyle {
        switch self {
        case .peace, .forgiveness: .cobalt
        case .strength, .love: .coral
        case .hope: .gold
        case .grief: .night
        case .thanks: .olive
        case .fear: .rose
        case .prayer: .lagoon
        case .wisdom: .garnet
        case .easter: .daybreak
        case .creation: .meadow
        case .family: .iris
        case .joy: .summer
        }
    }
}

public enum ArchStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case cobalt = "Cobalt"
    case coral = "Coral"
    case olive = "Olive"
    case night = "Night"
    case rose = "Rose"
    case gold = "Gold"
    // One more each month. See `Addition`.
    case lagoon = "Lagoon"
    case garnet = "Garnet"
    case daybreak = "Daybreak"
    case meadow = "Meadow"
    case iris = "Iris"
    case summer = "Summer"

    public var id: String { rawValue }
    public var isFree: Bool { self == .cobalt }
}

public enum PlusState: String, Codable, Sendable {
    case none
    case monthly
    case yearly

    public var isActive: Bool { self != .none }

    /// True when a plan ran out, was refunded or could not be paid for. Changing plans is not an end.
    public static func hasEnded(from old: PlusState, to new: PlusState) -> Bool {
        old.isActive && !new.isActive
    }
}

/// Everything the user can choose. Saved on the phone and shared with the widgets.
public struct Choices: Codable, Equatable, Sendable {
    public var bible: Bible = .kingJames
    /// `nil` is the free daily verse.
    public var topic: Topic?
    public var everyThreeHours = true
    public var style: ArchStyle = .cobalt
    public var reminderOn = false
    /// Minutes after midnight.
    public var reminderMinutes = 7 * 60
    public var finishedWelcome = false

    public init() {}

    public init(from decoder: Decoder) throws {
        // Each field falls back on its own, so an app update never wipes the user's choices.
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Choices()
        bible = (try? c.decode(Bible.self, forKey: .bible)) ?? d.bible
        topic = try? c.decode(Topic.self, forKey: .topic)
        everyThreeHours = (try? c.decode(Bool.self, forKey: .everyThreeHours)) ?? d.everyThreeHours
        style = (try? c.decode(ArchStyle.self, forKey: .style)) ?? d.style
        reminderOn = (try? c.decode(Bool.self, forKey: .reminderOn)) ?? d.reminderOn
        reminderMinutes = (try? c.decode(Int.self, forKey: .reminderMinutes)) ?? d.reminderMinutes
        finishedWelcome = (try? c.decode(Bool.self, forKey: .finishedWelcome)) ?? d.finishedWelcome
    }

    /// What is really in force. Without Plus the paid choices are ignored but stay saved.
    public func inForce(_ plus: PlusState) -> Choices {
        guard !plus.isActive else { return self }
        var c = self
        c.topic = nil
        c.style = .cobalt
        c.reminderOn = false
        return c
    }
}

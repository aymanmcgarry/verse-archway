import Foundation

public enum Bible: String, CaseIterable, Codable, Sendable {
    case kingJames
    case worldEnglish

    /// The Bible that a tap on the verse shows.
    public var other: Bible { self == .kingJames ? .worldEnglish : .kingJames }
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

    public var id: String { rawValue }

    public var style: ArchStyle {
        switch self {
        case .peace, .forgiveness: .cobalt
        case .strength, .love: .coral
        case .hope: .gold
        case .grief: .night
        case .thanks: .olive
        case .fear: .rose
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

    public var id: String { rawValue }
    public var isFree: Bool { self == .cobalt }
}

/// What the latest App Store update added, marked "New" in the app. `Tools/add_month.py` fills it in.
public enum Newest {
    public static let topic: Topic? = nil
    public static let style: ArchStyle? = nil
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
    /// The shape of the saved data. Raise it when a field changes its meaning, and turn older data into
    /// the new shape in `init(from:)`. Data saved before the first release has no version.
    public static let currentVersion = 1
    public private(set) var version = Choices.currentVersion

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

    /// The Bible to show at a moment: the chosen one, or the other one after a tap on the verse.
    public func bible(at date: Date, otherUntil: Date?) -> Bible {
        guard let otherUntil, date < otherUntil else { return bible }
        return bible.other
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

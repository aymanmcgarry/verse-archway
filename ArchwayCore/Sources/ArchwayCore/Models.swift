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

/// The four parts of a day that can each have a topic of their own.
public enum DayPart: Int, CaseIterable, Codable, Identifiable, Sendable {
    case morning, midday, evening, night

    public var id: Int { rawValue }

    /// The hour it begins. The night lasts until the next morning.
    public var hour: Int {
        switch self {
        case .morning: 5
        case .midday: 11
        case .evening: 17
        case .night: 21
        }
    }

    /// The light in the arch at that time.
    public var style: ArchStyle {
        switch self {
        case .morning: .gold
        case .midday: .olive
        case .evening: .coral
        case .night: .night
        }
    }

    public static func at(_ date: Date, _ calendar: Calendar = .current) -> DayPart {
        let hour = calendar.component(.hour, from: date)
        return allCases.last { $0.hour <= hour } ?? .night
    }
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
    /// Version 2 added the day, the kept verse, the photo and the second reminder. All fall back to off.
    public static let currentVersion = 2
    public private(set) var version = Choices.currentVersion

    public var bible: Bible = .kingJames
    /// `nil` is the free daily verse.
    public var topic: Topic?
    public var everyThreeHours = true
    /// One widget that follows the day: every part has its own topic. `topic` rests meanwhile.
    public var followsDay = false
    /// The arch takes the light of the hour too. `style` rests meanwhile.
    public var dayLight = true
    public var dayTopics: [Topic] = [.strength, .thanks, .hope, .peace]
    /// The id of the one verse that stays on the widgets. Everything above rests meanwhile.
    public var keptVerse: String?
    /// Since when the kept verse is being learned by heart. Its words hide day by day.
    public var learningSince: Date?
    public var style: ArchStyle = .cobalt
    /// The name of the user's own photo, which stands behind the arch.
    public var photo: String?
    public var reminderOn = false
    /// Minutes after midnight.
    public var reminderMinutes = 7 * 60
    public var nightReminderOn = false
    public var nightReminderMinutes = 21 * 60
    public var finishedWelcome = false

    public init() {}

    public init(from decoder: Decoder) throws {
        // Each field falls back on its own, so an app update never wipes the user's choices.
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Choices()
        bible = (try? c.decode(Bible.self, forKey: .bible)) ?? d.bible
        topic = try? c.decode(Topic.self, forKey: .topic)
        everyThreeHours = (try? c.decode(Bool.self, forKey: .everyThreeHours)) ?? d.everyThreeHours
        followsDay = (try? c.decode(Bool.self, forKey: .followsDay)) ?? d.followsDay
        dayLight = (try? c.decode(Bool.self, forKey: .dayLight)) ?? d.dayLight
        dayTopics = (try? c.decode([Topic].self, forKey: .dayTopics)) ?? d.dayTopics
        if dayTopics.count != DayPart.allCases.count { dayTopics = d.dayTopics }
        keptVerse = try? c.decode(String.self, forKey: .keptVerse)
        learningSince = try? c.decode(Date.self, forKey: .learningSince)
        style = (try? c.decode(ArchStyle.self, forKey: .style)) ?? d.style
        photo = try? c.decode(String.self, forKey: .photo)
        reminderOn = (try? c.decode(Bool.self, forKey: .reminderOn)) ?? d.reminderOn
        reminderMinutes = (try? c.decode(Int.self, forKey: .reminderMinutes)) ?? d.reminderMinutes
        nightReminderOn = (try? c.decode(Bool.self, forKey: .nightReminderOn)) ?? d.nightReminderOn
        nightReminderMinutes = (try? c.decode(Int.self, forKey: .nightReminderMinutes)) ?? d.nightReminderMinutes
        finishedWelcome = (try? c.decode(Bool.self, forKey: .finishedWelcome)) ?? d.finishedWelcome
    }

    /// The Bible to show at a moment: the chosen one, or the other one after a tap on the verse.
    public func bible(at date: Date, otherUntil: Date?) -> Bible {
        guard let otherUntil, date < otherUntil else { return bible }
        return bible.other
    }

    /// The colors to show at a moment.
    public func style(at date: Date, calendar: Calendar = .current) -> ArchStyle {
        followsDay && dayLight && keptVerse == nil ? DayPart.at(date, calendar).style : style
    }

    /// How far the kept verse is hidden: 0 shows every word, `ByHeart.steps` only first letters.
    public func hiding(at date: Date, calendar: Calendar = .current) -> Int {
        guard keptVerse != nil, let learningSince else { return 0 }
        // A clock that was set back must not hide anything.
        return max(0, min(ByHeart.steps, VerseLibrary.dayNumber(date, calendar) - VerseLibrary.dayNumber(learningSince, calendar)))
    }

    /// What is really in force. Without Plus the paid choices are ignored but stay saved.
    public func inForce(_ plus: PlusState) -> Choices {
        guard !plus.isActive else { return self }
        var c = self
        c.topic = nil
        c.followsDay = false
        c.keptVerse = nil
        c.learningSince = nil
        c.style = .cobalt
        c.photo = nil
        c.nightReminderOn = false
        return c
    }
}

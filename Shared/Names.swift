import ArchwayCore
import Foundation

// Names that people read, kept here so they can be translated.

extension Bible {
    var name: String {
        switch self {
        case .kingJames: String(localized: "King James")
        case .worldEnglish: String(localized: "World English Bible")
        }
    }

    /// On the button that shows the verse in this Bible.
    var tapName: String {
        switch self {
        case .kingJames: String(localized: "King James")
        case .worldEnglish: String(localized: "Today’s English")
        }
    }

    /// Both names in one line, for the list in Settings.
    var fullName: String { name == tapName ? name : "\(name) · \(tapName)" }

    var note: String {
        switch self {
        case .kingJames: String(localized: "The classic words")
        case .worldEnglish: String(localized: "The same verses in today’s English")
        }
    }
}

extension Topic {
    /// What people read. `rawValue` is only for saving.
    var name: String {
        switch self {
        case .peace: String(localized: "Peace", comment: "Topic of a group of Bible verses")
        case .strength: String(localized: "Strength", comment: "Topic of a group of Bible verses")
        case .hope: String(localized: "Hope", comment: "Topic of a group of Bible verses")
        case .grief: String(localized: "Grief", comment: "Topic of a group of Bible verses")
        case .thanks: String(localized: "Thanks", comment: "Topic of a group of Bible verses")
        case .fear: String(localized: "Fear", comment: "Topic of a group of Bible verses")
        case .love: String(localized: "Love", comment: "Topic of a group of Bible verses")
        case .forgiveness: String(localized: "Forgiveness", comment: "Topic of a group of Bible verses")
        }
    }
}

extension ArchStyle {
    /// What people read. `rawValue` is only for saving.
    var name: String {
        switch self {
        case .cobalt: String(localized: "Cobalt", comment: "Name of a color style")
        case .coral: String(localized: "Coral", comment: "Name of a color style")
        case .olive: String(localized: "Olive", comment: "Name of a color style")
        case .night: String(localized: "Night", comment: "Name of a color style")
        case .rose: String(localized: "Rose", comment: "Name of a color style")
        case .gold: String(localized: "Gold", comment: "Name of a color style")
        }
    }
}

extension DayPart {
    var name: String {
        switch self {
        case .morning: String(localized: "Morning")
        case .midday: String(localized: "Midday")
        case .evening: String(localized: "Evening")
        case .night: String(localized: "Night", comment: "Part of a day")
        }
    }
}

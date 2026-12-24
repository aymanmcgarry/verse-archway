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
        case .prayer: String(localized: "Prayer", comment: "Topic of a group of Bible verses")
        case .wisdom: String(localized: "Wisdom", comment: "Topic of a group of Bible verses")
        case .easter: String(localized: "Easter", comment: "Topic of a group of Bible verses")
        case .creation: String(localized: "Creation", comment: "Topic of a group of Bible verses")
        case .family: String(localized: "Family", comment: "Topic of a group of Bible verses")
        case .joy: String(localized: "Joy", comment: "Topic of a group of Bible verses")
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
        case .lagoon: String(localized: "Lagoon", comment: "Name of a color style")
        case .garnet: String(localized: "Garnet", comment: "Name of a color style")
        case .daybreak: String(localized: "Daybreak", comment: "Name of a color style")
        case .meadow: String(localized: "Meadow", comment: "Name of a color style")
        case .iris: String(localized: "Iris", comment: "Name of a color style")
        case .summer: String(localized: "Summer", comment: "Name of a color style")
        }
    }
}

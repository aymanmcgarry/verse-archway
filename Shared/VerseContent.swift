import ArchwayCore
import SwiftUI

/// What a widget, the app or a picture shows at one moment.
struct VerseContent: Equatable {
    let verse: Verse
    let bible: Bible
    let style: ArchStyle
    /// The user's own photo behind the arch.
    var photo: String?
    /// How far the words are hidden right now. 0 shows them all.
    var hiding = 0
    /// True on the days when words of this verse hide, also while a tap shows them.
    var isLearning = false

    var full: String { ByHeart.hide(verse.text(bible), step: hiding) }
    var short: String { ByHeart.hide(verse.short(bible), step: hiding) }
    /// A picture that is sent never hides words.
    var withAllWords: VerseContent { var c = self; c.hiding = 0; c.isLearning = false; return c }
    /// For VoiceOver.
    var spokenFull: String { ByHeart.spoken(verse.text(bible), step: hiding, blank: String(localized: "blank")) }
    var spokenShort: String { ByHeart.spoken(verse.short(bible), step: hiding, blank: String(localized: "blank")) }
}

extension VerseContent {
    /// `choices` must already be `inForce`.
    init(at date: Date, choices: Choices, otherUntil: Date?, wordsUntil: Date?) {
        let step = choices.hiding(at: date), shows = wordsUntil.map { date < $0 } ?? false
        self.init(verse: VerseLibrary.shared.verse(at: date, choices: choices), bible: choices.bible(at: date, otherUntil: otherUntil),
                  style: choices.style(at: date), photo: choices.photo, hiding: shows ? 0 : step, isLearning: step > 0)
    }
}

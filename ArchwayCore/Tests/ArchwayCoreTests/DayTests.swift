import XCTest
@testable import ArchwayCore

/// The widget that follows the day, the kept verse, learning by heart, the second reminder and the whole Bible.
final class DayTests: XCTestCase {
    let lib = VerseLibrary.shared
    func cal(_ zone: String = "America/Chicago") -> Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: zone)!; return c }
    func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0, _ c: Calendar? = nil) -> Date {
        (c ?? cal()).date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }
    func day(_ topics: [Topic] = [.strength, .thanks, .hope, .peace]) -> Choices { var c = Choices(); c.followsDay = true; c.dayTopics = topics; return c }
    func fresh() -> ChoicesStore { ChoicesStore(defaults: UserDefaults(suiteName: "t.\(UUID().uuidString)")!) }

    // MARK: The day

    /// Every half hour, with what must show written out again.
    func testEveryPartHasItsTopicAndItsLight() {
        let c = cal(), choices = day()
        for half in 0..<48 {
            let hour = half / 2, now = date(2027, 3, 3, hour, half % 2 * 30)
            let (topic, light): (Topic, ArchStyle) = hour < 5 || hour >= 21 ? (.peace, .night) : hour < 11 ? (.strength, .gold) : hour < 17 ? (.thanks, .olive) : (.hope, .coral)
            XCTAssertTrue(lib.topics[topic]!.contains(lib.verse(at: now, choices: choices, calendar: c)), "\(hour)")
            XCTAssertEqual(choices.style(at: now, calendar: c), light, "\(hour)")
            let next = hour < 5 ? date(2027, 3, 3, 5) : hour < 11 ? date(2027, 3, 3, 11) : hour < 17 ? date(2027, 3, 3, 17) : hour < 21 ? date(2027, 3, 3, 21) : date(2027, 3, 4, 5)
            XCTAssertEqual(lib.nextChange(after: now, choices: choices, calendar: c), next, "\(hour)")
        }
    }

    func testTheNightKeepsItsVerseAfterMidnight() {
        let c = cal(), choices = day()
        let night = lib.verse(at: date(2027, 3, 3, 21), choices: choices, calendar: c)
        XCTAssertEqual(lib.verse(at: date(2027, 3, 4, 4, 59), choices: choices, calendar: c), night)
        XCTAssertNotEqual(lib.verse(at: date(2027, 3, 4, 21), choices: choices, calendar: c), night, "Another verse the next night")
    }

    func testOneTopicAllDayStillGivesFourVersesAndTwoMonthsWithoutARepeat() {
        let c = cal(), choices = day([.grief, .grief, .grief, .grief])
        for d in 1...28 { XCTAssertEqual(Set([6, 12, 18, 22].map { lib.verse(at: date(2027, 2, d, $0), choices: choices, calendar: c).id }).count, 4) }
        let mornings = lib.changes(from: date(2027, 1, 1, 5), count: 240, choices: day(), calendar: c).filter { c.component(.hour, from: $0) == 5 }
        XCTAssertEqual(mornings.count, 60); XCTAssertEqual(Set(mornings.map { lib.verse(at: $0, choices: day(), calendar: c).id }).count, 60)
    }

    func testTheDayWhereClocksChange() {
        for zone in ["America/Chicago", "America/Havana", "America/Santiago", "Australia/Lord_Howe", "Asia/Kolkata", "Pacific/Auckland"] {
            let c = cal(zone)
            var d = date(2027, 1, 1, 12, 0, c)
            while d < date(2028, 1, 1, 12, 0, c) {
                let n = lib.nextChange(after: d, choices: day(), calendar: c)
                XCTAssertGreaterThan(n, d); XCTAssertLessThanOrEqual(n.timeIntervalSince(d), 10 * 3600, "\(zone) \(n)")
                XCTAssertNotEqual(DayPart.at(n, c), DayPart.at(n.addingTimeInterval(-1), c), "\(zone) \(n)")
                d = n
            }
        }
    }

    func testTheChosenStyleCanStayAllDay() {
        var c = day(); c.style = .rose; c.dayLight = false
        for hour in [3, 8, 13, 18, 22] { XCTAssertEqual(c.style(at: date(2027, 3, 3, hour), calendar: cal()), .rose) }
    }

    // MARK: One verse that stays

    func testAKeptVerseStays() {
        var c = day(); c.style = .rose; c.keptVerse = "PSA 23:1"
        for hour in 0..<24 {
            XCTAssertEqual(lib.verse(at: date(2027, 3, 3, hour), choices: c, calendar: cal()).id, "PSA 23:1")
            XCTAssertEqual(c.style(at: date(2027, 3, 3, hour), calendar: cal()), .rose, "Its light doesn't wander")
        }
        XCTAssertEqual(lib.nextChange(after: date(2027, 3, 3, 9), choices: c, calendar: cal()), date(2027, 3, 4))
        c.keptVerse = "GONE 1:1"; c.dayLight = true
        XCTAssertTrue(lib.topics[.strength]!.contains(lib.verse(at: date(2027, 3, 3, 9), choices: c, calendar: cal())), "A verse this version doesn't know leaves the day in place")
        XCTAssertEqual(lib.nextChange(after: date(2027, 3, 3, 9), choices: c, calendar: cal()), date(2027, 3, 3, 11))
    }

    func testWithoutPlusNothingNewIsInForceButEverythingIsKept() {
        var c = day([.love, .love, .fear, .peace]); c.keptVerse = "PSA 23:1"; c.learningSince = date(2027, 3, 1); c.photo = "a.jpg"
        c.reminderOn = true; c.nightReminderOn = true; c.nightReminderMinutes = 1300
        let free = c.inForce(.none)
        XCTAssertFalse(free.followsDay); XCTAssertNil(free.keptVerse); XCTAssertNil(free.learningSince); XCTAssertNil(free.photo); XCTAssertFalse(free.nightReminderOn)
        XCTAssertTrue(free.reminderOn, "The daily reminder is free")
        XCTAssertEqual(free.hiding(at: date(2027, 3, 9), calendar: cal()), 0); XCTAssertEqual(free.style(at: date(2027, 3, 9, 22), calendar: cal()), .cobalt)
        XCTAssertEqual(c.inForce(.monthly), c); XCTAssertEqual(c.inForce(.yearly), c)
        let s = fresh(); s.choices = c; XCTAssertEqual(s.choices, c, "Survives closing the app")
    }

    // MARK: By heart

    func testWordsHideDayByDay() {
        var c = Choices(); c.keptVerse = "PSA 23:1"; c.learningSince = date(2027, 3, 1, 22)
        XCTAssertEqual((0...8).map { c.hiding(at: date(2027, 3, 1 + $0, 8), calendar: cal()) }, [0, 1, 2, 3, 4, 5, 6, 6, 6])
        XCTAssertEqual(c.hiding(at: date(2027, 2, 1), calendar: cal()), 0, "A clock that was set back")
        c.keptVerse = nil; XCTAssertEqual(c.hiding(at: date(2027, 3, 9), calendar: cal()), 0)
    }

    func testHidingOnlyAddsAndKeepsEveryFirstLetter() {
        let text = "The LORD’S word is my shepherd; I shall not want."
        XCTAssertEqual(ByHeart.hide(text, step: 0), text)
        XCTAssertEqual(ByHeart.hide(text, step: 6), "T__ L_____ w___ i_ m_ s_______; I s____ n__ w___.")
        XCTAssertEqual(ByHeart.spoken("I am here", step: 6, blank: "blank"), "I blank blank")
        for verse in lib.all {
            for bible in Bible.allCases {
                let text = verse.text(bible)
                var before = 0
                for step in 0...ByHeart.steps {
                    let hidden = ByHeart.hide(text, step: step), lines = hidden.filter { $0 == "_" }.count
                    XCTAssertEqual(hidden.count, text.count); XCTAssertTrue(zip(hidden, text).allSatisfy { $0 == $1 || $0 == "_" })
                    XCTAssertTrue(step == 0 ? lines == 0 : lines >= before, verse.id); before = lines
                }
                XCTAssertGreaterThan(before, 0)
            }
        }
        for count in 1...80 {
            XCTAssertEqual(ByHeart.hiddenWords(of: count, step: ByHeart.steps).count, count)
            for step in 1...ByHeart.steps { XCTAssertTrue(ByHeart.hiddenWords(of: count, step: step - 1).isSubset(of: ByHeart.hiddenWords(of: count, step: step))) }
        }
    }

    func testATapShowsTheHiddenWordsForAMinute() {
        let s = fresh(), c = cal(), now = date(2027, 3, 5, 9)
        var choices = Choices(); choices.keptVerse = "PSA 23:1"; choices.learningSince = date(2027, 3, 1); s.choices = choices
        s.tapVerse(at: now, plus: .monthly, calendar: c)
        XCTAssertEqual(s.showsWordsUntil, now.addingTimeInterval(60)); XCTAssertNil(s.otherBibleUntil)
        s.tapVerse(at: now.addingTimeInterval(5), plus: .monthly, calendar: c); XCTAssertNil(s.showsWordsUntil, "A second tap hides them again")
        s.tapVerse(at: now, plus: .none, calendar: c)
        XCTAssertNil(s.showsWordsUntil); XCTAssertEqual(s.otherBibleUntil, date(2027, 3, 6), "Plus ended, so a tap turns the free verse")
        s.otherBibleUntil = nil; s.tapVerse(at: date(2027, 3, 1, 12), plus: .monthly, calendar: c)
        XCTAssertNotNil(s.otherBibleUntil, "On the first day nothing is hidden yet")
    }

    // MARK: Reminders

    func testTwoRemindersADay() {
        var c = day(); c.reminderOn = true; c.reminderMinutes = 7 * 60; c.nightReminderOn = true; c.nightReminderMinutes = 21 * 60 + 30
        let items = ReminderPlan.items(from: date(2027, 3, 3, 8), choices: c, calendar: cal())
        XCTAssertEqual(items.count, 60); XCTAssertEqual(items.prefix(3).map { [$0.date.day, $0.date.hour, $0.date.minute] }, [[3, 21, 30], [4, 7, 0], [4, 21, 30]])
        for item in items { XCTAssertEqual(item.title, lib.verse(at: cal().date(from: item.date)!, choices: c, calendar: cal()).ref) }
        c.reminderOn = false
        XCTAssertEqual(Set(ReminderPlan.items(from: date(2027, 3, 3, 8), choices: c, calendar: cal()).map(\.date.hour)), [21], "The night one alone")
        c.reminderOn = true; c.nightReminderMinutes = c.reminderMinutes
        let once = ReminderPlan.items(from: date(2027, 3, 3, 6), choices: c, calendar: cal())
        XCTAssertEqual(Set(once.map(\.date)).count, once.count, "Never two at the same minute")
        XCTAssertEqual(ReminderPlan.items(from: date(2027, 3, 3, 8), choices: c.inForce(.none), calendar: cal()).count, 60, "One a day is free")
    }

    // MARK: Saved data

    /// Exactly what version 2 saves. Never edit it.
    private let savedByVersion2 = #"{"version":2,"bible":"worldEnglish","topic":"Hope","everyThreeHours":false,"followsDay":true,"dayLight":false,"dayTopics":["Love","Fear","Grief","Peace"],"keptVerse":"PSA 23:1","learningSince":800000000,"style":"Gold","photo":"p.jpg","reminderOn":true,"reminderMinutes":1290,"nightReminderOn":true,"nightReminderMinutes":1300,"finishedWelcome":true}"#

    func testOpensWhatVersion2Saved() throws {
        let c = try JSONDecoder().decode(Choices.self, from: Data(savedByVersion2.utf8))
        XCTAssertTrue(c.followsDay); XCTAssertFalse(c.dayLight); XCTAssertEqual(c.dayTopics, [.love, .fear, .grief, .peace]); XCTAssertEqual(c.keptVerse, "PSA 23:1")
        XCTAssertEqual(c.learningSince, Date(timeIntervalSinceReferenceDate: 800000000)); XCTAssertEqual(c.photo, "p.jpg")
        XCTAssertTrue(c.nightReminderOn); XCTAssertEqual(c.nightReminderMinutes, 1300); XCTAssertEqual(c.style, .gold); XCTAssertTrue(c.finishedWelcome)
        if Choices.currentVersion == 2 {
            let saved = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(c)) as? [String: Any]), first = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(savedByVersion2.utf8)) as? [String: Any])
            XCTAssertEqual(Set(saved.keys), Set(first.keys), "The saved data changed. Raise the version and add a test like this one.")
        }
        let short = try JSONDecoder().decode(Choices.self, from: Data(#"{"dayTopics":["Love"]}"#.utf8))
        XCTAssertEqual(short.dayTopics.count, 4, "A damaged list must not close the app")
        let unknown = try JSONDecoder().decode(Choices.self, from: Data(#"{"dayTopics":["Love","Love","Love","Mauve"]}"#.utf8))
        XCTAssertEqual(unknown.dayTopics, Choices().dayTopics)
    }

    // MARK: The whole Bible

    private var scripture: Scripture {
        Scripture(folder: URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../App/BibleText").standardized)
    }

    func testTheWholeBibleIsThere() {
        XCTAssertEqual(Book.all.count, 66); XCTAssertEqual(Book.oldTestament.last?.name, "Malachi"); XCTAssertEqual(Book.newTestament.first?.name, "Matthew")
        for (bible, count) in [(Bible.kingJames, 31102), (.worldEnglish, 31098)] {
            var all = 0
            for book in Book.all {
                let lines = scripture.lines(book.id, bible); all += lines.count
                XCTAssertEqual(Set(lines.map(\.place.chapter)), Set(1...book.chapters), "\(book.name) \(bible)")
                XCTAssertEqual(Set(lines.map(\.place)).count, lines.count, book.name)
                XCTAssertTrue(zip(lines, lines.dropFirst()).allSatisfy { ($0.place.chapter, $0.place.verse!) < ($1.place.chapter, $1.place.verse!) }, book.name)
            }
            XCTAssertEqual(all, count)
        }
    }

    /// Every verse of the widgets can be opened in its chapter, and says the same there.
    func testEveryWidgetVerseIsFoundInItsChapter() throws {
        let letters = { (s: String) in s.lowercased().filter(\.isLetter) }
        var books: [String: [Passage: String]] = [:]
        for verse in lib.all {
            let place = try XCTUnwrap(Passage(verse), verse.id)
            for bible in Bible.allCases {
                let key = "\(place.book) \(bible)"
                if books[key] == nil { books[key] = Dictionary(uniqueKeysWithValues: scripture.lines(place.book, bible).map { ($0.place, $0.text) }) }
                XCTAssertEqual(letters(books[key]?[place] ?? ""), letters(verse.text(bible)), verse.id)
            }
            XCTAssertEqual(place.title, verse.ref)
        }
    }

    func testTurningPagesVisitsEveryChapter() {
        var place = Passage(book: "GEN", chapter: 1), count = 1
        XCTAssertNil(place.previous)
        while let next = place.next { XCTAssertEqual(next.previous, place); place = next; count += 1 }
        XCTAssertEqual(count, 1189); XCTAssertEqual(place, Passage(book: "REV", chapter: 22))
    }

    func testSearch() {
        XCTAssertEqual(scripture.search("still waters", .kingJames, limit: 50).lines.map(\.place.title), ["Psalm 23:2"])
        XCTAssertEqual(scripture.search("STILL WATERS", .worldEnglish, limit: 50).lines.map(\.place.title), ["Psalm 23:2"])
        XCTAssertFalse(scripture.search("don't be afraid", .worldEnglish, limit: 5).lines.isEmpty, "A straight apostrophe finds a curly one")
        // Commas, capitals and accents hide nothing.
        for (typed, title) in [("be still and know", "Psalm 46:10"), ("the lord is my shepherd i shall not want", "Psalm 23:1"), ("Be still, and know!", "Psalm 46:10"),
                               ("for god so loved the world that he", "John 3:16"), ("fear not for i am with thee", "Isaiah 43:5"), ("bé still and know", "Psalm 46:10")] {
            let found = scripture.search(typed, .kingJames, limit: 50)
            XCTAssertTrue(found.lines.contains { $0.place.title == title }, typed); XCTAssertEqual(found.bible, .kingJames, typed)
        }
        // Not next to each other: verses with all of the words, the last one perhaps not typed to its end.
        let apart = scripture.search("faith hope chari", .kingJames, limit: 50)
        XCTAssertTrue(apart.lines.contains { $0.place.title == "1 Corinthians 13:13" }); XCTAssertLessThan(apart.lines.count, 10)
        XCTAssertTrue(scripture.search("aith hope charity", .kingJames, limit: 50).lines.isEmpty, "Whole words only")
        XCTAssertEqual(scripture.search("the and", .kingJames, limit: 30).lines.count, 30)
        XCTAssertEqual(scripture.search("ark", .kingJames, limit: 1).lines.map(\.place.title), ["Genesis 6:14"], "Not the darkness of Genesis 1:2")
        // Words that only the other Bible has.
        let other = scripture.search("the lord is my shepherd", .worldEnglish, limit: 50)
        XCTAssertEqual(other.lines.map(\.place.title), ["Psalm 23:1"]); XCTAssertEqual(other.bible, .kingJames)
        XCTAssertEqual(scripture.search("telephone", .worldEnglish, limit: 5).bible, .worldEnglish)
        XCTAssertEqual(scripture.search("love", .kingJames, limit: 20).lines.count, 20)
        XCTAssertTrue(scripture.search("telephone", .kingJames, limit: 5).lines.isEmpty); XCTAssertTrue(scripture.search(" a ", .kingJames, limit: 5).lines.isEmpty)
        for (typed, title) in [("John 3:16", "John 3:16"), ("ps 23", "Psalm 23"), ("1 cor 13", "1 Corinthians 13"), ("1john 4.8", "1 John 4:8"), ("song of songs 2", "Song of Solomon 2"), ("Phil 4:6", "Philippians 4:6")] {
            XCTAssertEqual(Scripture.place(typed)?.title, title, typed)
        }
        for typed in ["John 3:16-17", "john 3:16–17", "John 3:16, 17"] { XCTAssertEqual(Scripture.place(typed)?.title, "John 3:16", typed) }
        for typed in ["John", "John 99", "love 3", "23", "3:16", ""] { XCTAssertNil(Scripture.place(typed), typed) }
    }
}

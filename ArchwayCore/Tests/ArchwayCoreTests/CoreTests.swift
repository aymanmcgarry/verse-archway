import XCTest
@testable import ArchwayCore

final class CoreTests: XCTestCase {
    let lib = VerseLibrary.shared
    func cal(_ zone: String = "America/Chicago") -> Calendar {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: zone)!; return c
    }
    func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0, _ c: Calendar? = nil) -> Date {
        let c = c ?? cal(); return c.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }
    func topic(_ t: Topic, _ three: Bool = true) -> Choices { var c = Choices(); c.topic = t; c.everyThreeHours = three; return c }

    func testLibraryIsComplete() {
        XCTAssertEqual(lib.daily.count, 366)
        XCTAssertEqual(Set(lib.daily.map(\.id)).count, 366)
        for t in Topic.allCases {
            // The first eight have 60 verses. Later ones have 30 or more.
            let ids = lib.topics[t]!.map(\.id), first = Topic.allCases.prefix(8).contains(t)
            XCTAssertEqual(Set(ids).count, ids.count, t.rawValue)
            XCTAssertTrue(first ? ids.count == 60 : ids.count >= 30, "\(t.rawValue) \(ids.count)")
        }
    }

    func testEveryShortPartIsInsideItsVerse() {
        let words = { (s: String) in s.replacingOccurrences(of: "’", with: "").split { !$0.isLetter }.map(String.init) }
        for v in lib.daily + lib.topics.values.flatMap({ $0 }) {
            for b in Bible.allCases {
                let full = words(v.text(b)), part = words(v.short(b))
                XCTAssertFalse(part.isEmpty, v.id)
                XCTAssertTrue((0...(full.count - part.count)).contains { Array(full[$0..<($0 + part.count)]) == part }, "\(v.id) \(v.short(b))")
                XCTAssertLessThanOrEqual(v.short(b).count, 92, v.id)
                XCTAssertLessThanOrEqual(v.text(b).count, 210, v.id)
            }
        }
    }

    func testNoRepeatWithinAYearIncludingLeapDay() {
        let c = cal()
        for (year, days) in [(2027, 365), (2028, 366)] {
            let ids = (0..<days).map { lib.verse(at: c.date(byAdding: .day, value: $0, to: date(year, 1, 1, 12))!, choices: Choices(), calendar: c).id }
            XCTAssertEqual(Set(ids).count, days)
        }
    }

    /// The age rating answers say the app never mentions weapons, alcohol, drugs or gambling.
    func testNoVerseChangesTheAgeRating() {
        let words = ["sword", "spear", "weapon", "wine", "drunk", "murder", "whore", "adulter", "lust"]
        for verse in VerseLibrary.shared.all {
            for text in [verse.text(.kingJames), verse.text(.worldEnglish)] {
                for word in words { XCTAssertNil(text.range(of: "\\b\(word)", options: [.regularExpression, .caseInsensitive]), "\(verse.id): \(word)") }
            }
        }
    }

    func testChristmas() {
        XCTAssertEqual(lib.verse(at: date(2026, 12, 25, 9), choices: Choices(), calendar: cal()).ref, "Luke 2:11")
    }

    func testDailyVerseChangesAtMidnightOnly() {
        let c = cal()
        let a = lib.verse(at: date(2026, 12, 24, 0, 0), choices: Choices(), calendar: c)
        XCTAssertEqual(a, lib.verse(at: date(2026, 12, 24, 23, 59), choices: Choices(), calendar: c))
        XCTAssertNotEqual(a, lib.verse(at: date(2026, 12, 25, 0, 0), choices: Choices(), calendar: c))
        XCTAssertEqual(lib.nextChange(after: date(2026, 12, 24, 15), choices: Choices(), calendar: c), date(2026, 12, 25))
    }

    func testTopicChangesEveryThreeHoursAndRunsAWeek() {
        let c = cal(), ch = topic(.peace)
        let dates = lib.changes(from: date(2027, 1, 5), count: 60, choices: ch, calendar: c)
        XCTAssertEqual(dates[1], date(2027, 1, 5, 3)); XCTAssertEqual(dates[8], date(2027, 1, 6))
        XCTAssertEqual(Set(dates.map { lib.verse(at: $0, choices: ch, calendar: c).id }).count, 60)
        XCTAssertEqual(lib.verse(at: date(2027, 1, 5, 3), choices: ch, calendar: c), lib.verse(at: date(2027, 1, 5, 5, 59), choices: ch, calendar: c))
    }

    func testTopicOnceADay() {
        let c = cal(), ch = topic(.hope, false)
        let dates = lib.changes(from: date(2027, 1, 5, 10), count: 61, choices: ch, calendar: c)
        XCTAssertEqual(dates[1], date(2027, 1, 6))
        XCTAssertEqual(Set(dates.prefix(60).map { lib.verse(at: $0, choices: ch, calendar: c).id }).count, 60)
    }

    func testClockChangesInSeveralZones() {
        // Havana and Santiago change their clocks at midnight.
        for zone in ["America/Chicago", "America/Havana", "America/Santiago", "Australia/Lord_Howe", "Asia/Kolkata", "Pacific/Auckland"] {
            let c = cal(zone)
            for ch in [Choices(), topic(.love)] {
                var d = date(2027, 1, 1, 12, 0, c)
                let end = date(2028, 1, 1, 12, 0, c)
                while d < end {
                    let n = lib.nextChange(after: d, choices: ch, calendar: c)
                    XCTAssertGreaterThan(n, d)
                    XCTAssertLessThanOrEqual(n.timeIntervalSince(d), 25 * 3600)
                    XCTAssertNotEqual(lib.verse(at: n, choices: ch, calendar: c), lib.verse(at: n.addingTimeInterval(-1), choices: ch, calendar: c), "\(zone) \(n)")
                    d = n
                }
            }
        }
    }

    func testBuddhistCalendarUsesTheSameVerse() {
        var b = Calendar(identifier: .buddhist); b.timeZone = cal().timeZone
        let d = date(2026, 12, 25, 9)
        XCTAssertEqual(lib.verse(at: d, choices: Choices(), calendar: b), lib.verse(at: d, choices: Choices(), calendar: cal()))
        XCTAssertEqual(lib.verse(at: d, choices: topic(.fear), calendar: b), lib.verse(at: d, choices: topic(.fear), calendar: cal()))
    }

    func testWithoutPlusPaidChoicesAreIgnoredButKept() {
        var c = topic(.grief); c.style = .rose; c.reminderOn = true; c.bible = .worldEnglish
        let free = c.inForce(.none)
        XCTAssertNil(free.topic); XCTAssertEqual(free.style, .cobalt); XCTAssertFalse(free.reminderOn)
        XCTAssertEqual(free.bible, .worldEnglish)
        XCTAssertEqual(c.inForce(.yearly), c); XCTAssertEqual(c.inForce(.monthly), c)
        XCTAssertTrue(PlusState.hasEnded(from: .yearly, to: .none))
        XCTAssertTrue(PlusState.hasEnded(from: .monthly, to: .none))
        XCTAssertFalse(PlusState.hasEnded(from: .yearly, to: .monthly)); XCTAssertFalse(PlusState.hasEnded(from: .monthly, to: .yearly))
        XCTAssertFalse(PlusState.hasEnded(from: .none, to: .none))
    }

    func testTapShowsTheOtherBibleUntilTheNextVerse() {
        let s = ChoicesStore(defaults: UserDefaults(suiteName: "t.\(UUID().uuidString)")!), c = cal()
        func bible(_ d: Date) -> Bible { s.choices.inForce(s.plus).bible(at: d, otherUntil: s.otherBibleUntil) }
        let noon = date(2026, 12, 24, 12)
        XCTAssertEqual(bible(noon), .kingJames)
        s.swapBible(at: noon, calendar: c); XCTAssertEqual(bible(noon), .worldEnglish)
        XCTAssertEqual(bible(date(2026, 12, 24, 23, 59)), .worldEnglish)
        XCTAssertEqual(bible(date(2026, 12, 25)), .kingJames, "The next verse is in the chosen Bible")
        XCTAssertEqual(s.choices.bible, .kingJames, "The choice itself never changes")
        s.swapBible(at: noon, calendar: c); XCTAssertEqual(bible(noon), .kingJames, "A second tap goes back")
        // Yesterday's tap is over, so today's tap swaps again.
        s.swapBible(at: noon, calendar: c); s.swapBible(at: date(2026, 12, 25, 8), calendar: c)
        XCTAssertEqual(bible(date(2026, 12, 25, 9)), .worldEnglish)
        // With a Plus topic it lasts until the next change, three hours at most.
        s.otherBibleUntil = nil; s.choices = topic(.hope); s.plus = .yearly
        s.swapBible(at: noon.addingTimeInterval(60), calendar: c)
        XCTAssertEqual(s.otherBibleUntil, date(2026, 12, 24, 15))
        // Every verse reads differently in the two Bibles often enough to be worth a tap.
        let same = VerseLibrary.shared.all.filter { $0.text(.kingJames) == $0.text(.worldEnglish) }.count
        XCTAssertLessThan(Double(same) / Double(VerseLibrary.shared.all.count), 0.05, "\(same) verses are the same in both")
    }

    /// Someone who never paid, someone with Plus and someone whose Plus ended with everything paid still saved, at every half hour of
    /// a day. What must show is written out here again, so a mix-up of the saved and the real choices can't hide itself.
    func testThreePeopleAllDay() {
        let c = cal()
        for bible in Bible.allCases {
            for three in [true, false] {
                var paid = topic(.grief, three); paid.bible = bible; paid.style = .rose; paid.reminderOn = true; paid.reminderMinutes = 9 * 60 + 30
                var new = Choices(); new.bible = bible
                for (who, saved, plus) in [("never paid", new, PlusState.none), ("monthly", paid, .monthly), ("yearly", paid, .yearly), ("ended", paid, .none)] {
                    let s = ChoicesStore(defaults: UserDefaults(suiteName: "t.\(UUID().uuidString)")!)
                    s.choices = saved; s.plus = plus
                    let real = s.choices.inForce(s.plus), has = plus != .none
                    XCTAssertEqual(real.bible, bible, who); XCTAssertEqual(real.topic, has ? .grief : nil, who); XCTAssertEqual(real.style, has ? .rose : .cobalt, who)
                    XCTAssertEqual(real.reminderOn, has, who); XCTAssertEqual(real.reminderMinutes, saved.reminderMinutes, who)
                    XCTAssertEqual(ReminderPlan.items(from: date(2026, 12, 24, 6), choices: real, calendar: c).count, has ? 60 : 0, who)
                    for half in 0..<48 {
                        let now = date(2026, 12, 24, half / 2, half % 2 * 30), at = "\(who), \(bible), \(three), \(half / 2):\(half % 2 * 30)"
                        // Days since January 1, 2024: 366 in 2024, 365 in 2025 and 357 in 2026.
                        let days = 366 + 365 + 357, grief = lib.topics[.grief]!
                        let verse = !has ? lib.daily[358] : three ? grief[(days * 8 + half / 6) % 60] : grief[days % 60]
                        XCTAssertEqual(lib.verse(at: now, choices: real, calendar: c), verse, at)
                        let next = has && three ? date(2026, 12, 24, (half / 6 + 1) * 3) : date(2026, 12, 25)
                        XCTAssertEqual(lib.nextChange(after: now, choices: real, calendar: c), next, at)
                        s.swapBible(at: now, calendar: c); XCTAssertEqual(s.otherBibleUntil, next, "\(at): how long the other Bible stays")
                        XCTAssertEqual(real.bible(at: next.addingTimeInterval(-1), otherUntil: s.otherBibleUntil), bible.other, at)
                        XCTAssertEqual(real.bible(at: next, otherUntil: s.otherBibleUntil), bible, at)
                        s.swapBible(at: now, calendar: c); XCTAssertNil(s.otherBibleUntil, at)
                        XCTAssertEqual(s.choices, saved, "\(at): a tap changes nothing that is saved")
                    }
                }
            }
        }
    }

    func testStoreRoundTripAndOldData() throws {
        let d = UserDefaults(suiteName: "t.\(UUID().uuidString)")!
        let s = ChoicesStore(defaults: d)
        XCTAssertEqual(s.choices, Choices()); XCTAssertEqual(s.plus, .none)
        XCTAssertFalse(s.sawPlusPage); s.sawPlusPage = true; XCTAssertTrue(ChoicesStore(defaults: d).sawPlusPage)
        var c = topic(.thanks); c.reminderMinutes = 1234; c.finishedWelcome = true
        s.choices = c; s.plus = .monthly
        XCTAssertEqual(s.choices, c); XCTAssertEqual(s.plus, .monthly)
        let old = try JSONDecoder().decode(Choices.self, from: Data(#"{"bible":"worldEnglish","style":"Mauve"}"#.utf8))
        XCTAssertEqual(old.bible, .worldEnglish); XCTAssertEqual(old.style, .cobalt); XCTAssertNil(old.topic)
    }

    func testReminderMatchesTheWidgetVerse() {
        let c = cal(); var ch = topic(.peace); ch.reminderOn = true
        let now = date(2027, 3, 10, 7, 0)
        let items = ReminderPlan.items(from: now, choices: ch, calendar: c)
        XCTAssertEqual(items.count, 60)
        XCTAssertEqual(items[0].date.day, 11, "7:00 has just passed, so the first one is tomorrow")
        for i in items {
            XCTAssertEqual(i.date.hour, 7)
            XCTAssertEqual(i.title, lib.verse(at: c.date(from: i.date)!, choices: ch, calendar: c).ref)
        }
        ch.reminderOn = false
        XCTAssertTrue(ReminderPlan.items(from: now, choices: ch, calendar: c).isEmpty)
    }

    /// Someone with Plus can have the reminder with the free daily verse too, and it speaks the chosen Bible.
    func testReminderCarriesTheChosenVerseAndBible() {
        for topic in [nil, Topic.hope] {
            for bible in Bible.allCases {
                var choices = Choices(); choices.reminderOn = true; choices.topic = topic; choices.bible = bible
                let items = ReminderPlan.items(from: date(2026, 12, 24, 6), choices: choices, calendar: cal()), what = "\(topic?.rawValue ?? "daily"), \(bible)"
                XCTAssertEqual(items.count, 60, what)
                for (day, item) in items.enumerated() {
                    let verse = lib.verse(at: date(2026, 12, 24 + day, 7), choices: choices, calendar: cal())
                    XCTAssertEqual(item.title, verse.ref, what); XCTAssertEqual(item.body, verse.short(bible), what)
                }
            }
        }
    }

    func testLinesFollowTheArch() {
        let width: (String) -> Double = { Double($0.count) * 0.5 }
        let text = "From the rising of the sun unto the going down of the same the LORD’S name is to be praised."
        let t = DoorText.fit(text, opening: 120, height: 100, margin: 7, sizes: 7...17, width: width)
        XCTAssertEqual(t.lines.joined(separator: " "), text)
        XCTAssertGreaterThan(t.size, 9)
        for (i, line) in t.lines.enumerated() {
            let room = DoorText.room(at: t.top + (Double(i) + 0.15) * t.lineHeight, opening: 120, margin: 7)
            XCTAssertLessThanOrEqual(width(line) * t.size, room + 0.001)
        }
        XCTAssertEqual(DoorText.fit("Jesus wept.", opening: 120, height: 100, margin: 7, sizes: 7...17, width: width).size, 17)
    }

    /// Exactly what version 1 saves. Never edit it: every later version of the app must still open it.
    private let savedByVersion1 = #"{"version":1,"bible":"worldEnglish","topic":"Hope","everyThreeHours":false,"style":"Gold","reminderOn":true,"reminderMinutes":1290,"finishedWelcome":true}"#

    func testOpensWhatVersion1Saved() throws {
        let d = UserDefaults(suiteName: "t.\(UUID().uuidString)")!
        d.set(Data(savedByVersion1.utf8), forKey: "choices"); d.set("monthly", forKey: "plus"); d.set(true, forKey: "sawPlusPage")
        let s = ChoicesStore(defaults: d), c = s.choices
        XCTAssertEqual(c.bible, .worldEnglish); XCTAssertEqual(c.topic, .hope); XCTAssertFalse(c.everyThreeHours)
        XCTAssertEqual(c.style, .gold); XCTAssertTrue(c.reminderOn); XCTAssertEqual(c.reminderMinutes, 1290)
        XCTAssertTrue(c.finishedWelcome); XCTAssertEqual(s.plus, .monthly); XCTAssertTrue(s.sawPlusPage)

        s.choices = c
        let saved = try XCTUnwrap(JSONSerialization.jsonObject(with: d.data(forKey: "choices")!) as? [String: Any])
        XCTAssertEqual(saved["version"] as? Int, Choices.currentVersion)
        if Choices.currentVersion == 1 {
            let first = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(savedByVersion1.utf8)) as? [String: Any])
            XCTAssertEqual(Set(saved.keys), Set(first.keys), "The saved data changed. Raise the version and add a test like this one.")
        }
    }

    /// Exactly what version 1 saves. Never edit it.
    private let favoritesByVersion1 = #"{"version":1,"ids":["PSA 23:1","GONE 1:1","1CO 16:14"]}"#

    func testFavorites() throws {
        let d = UserDefaults(suiteName: "t.\(UUID().uuidString)")!, s = ChoicesStore(defaults: d)
        let a = lib.all[0], b = lib.all[1]
        XCTAssertEqual(s.favorites, Favorites())
        s.favorites.toggle(a); s.favorites.toggle(b)
        XCTAssertEqual(ChoicesStore(defaults: d).favorites.ids, [b.id, a.id], "Newest first")
        s.favorites.toggle(b); XCTAssertFalse(s.favorites.contains(b)); XCTAssertTrue(s.favorites.contains(a))
        XCTAssertEqual(s.favorites.text(.kingJames, name: "King James"), "\(a.text(.kingJames))\n\(a.ref) (King James)")

        d.set(Data(favoritesByVersion1.utf8), forKey: "favorites")
        XCTAssertEqual(lib.verses(s.favorites.ids).map(\.ref), ["Psalm 23:1", "1 Corinthians 16:14"])
        s.favorites.toggle(a)
        XCTAssertTrue(s.favorites.ids.contains("GONE 1:1"), "A verse this version doesn't know is not thrown away")
        let saved = try XCTUnwrap(JSONSerialization.jsonObject(with: d.data(forKey: "favorites")!) as? [String: Any])
        XCTAssertEqual(saved["version"] as? Int, 1); XCTAssertEqual(Set(saved.keys), ["version", "ids"])
        d.set(Data("broken".utf8), forKey: "favorites"); XCTAssertEqual(s.favorites, Favorites())
    }

    func testDamagedSettingsFallBackSafely() {
        let d = UserDefaults(suiteName: "t.\(UUID().uuidString)")!
        let s = ChoicesStore(defaults: d)
        for broken in ["", "{", "[]", #"{"bible":7,"topic":"Peace","reminderMinutes":"x"}"#] {
            d.set(Data(broken.utf8), forKey: "choices")
            _ = s.choices
        }
        d.set("not data", forKey: "choices"); d.set("gold", forKey: "plus")
        XCTAssertEqual(s.choices, Choices()); XCTAssertEqual(s.plus, .none)
    }

    func testFreeLimitIsOneVerseADay() {
        XCTAssertEqual(ArchStyle.allCases.filter(\.isFree), [.cobalt], "Exactly one style is free")
        // Every hour of one day, with every paid choice made but not paid for.
        let c = cal(); var ch = topic(.hope); ch.style = .gold; ch.reminderOn = true
        let free = ch.inForce(.none)
        let seen = Set((0..<24).map { lib.verse(at: date(2027, 5, 6, $0, 30), choices: free, calendar: c).id })
        XCTAssertEqual(seen.count, 1)
        XCTAssertEqual(free.style, .cobalt)
        XCTAssertFalse(free.reminderOn)
    }

    /// The paid page and the store page promise at least this much. Updates only ever add to it.
    func testNothingPromisedIsMissing() {
        XCTAssertGreaterThanOrEqual(Topic.allCases.count, 8); XCTAssertGreaterThanOrEqual(ArchStyle.allCases.count, 6)
        XCTAssertEqual(lib.topics.count, Topic.allCases.count)
    }

    /// The mark sits on the last topic and style, or on none in the first version.
    func testNewMarkIsOnTheLatestAddition() {
        XCTAssertEqual(Newest.topic == nil, Newest.style == nil)
        if let topic = Newest.topic {
            XCTAssertEqual(topic, Topic.allCases.last); XCTAssertEqual(Newest.style, ArchStyle.allCases.last)
            XCTAssertEqual(topic.style, Newest.style)
        }
    }

    func testRatingRequestWaitsAndIsRare() {
        let first = date(2027, 1, 1, 12), day = 86400.0
        XCTAssertFalse(RatingRule.mayAsk(firstDay: nil, lastAsked: nil, now: first))
        XCTAssertFalse(RatingRule.mayAsk(firstDay: first, lastAsked: nil, now: first))
        XCTAssertFalse(RatingRule.mayAsk(firstDay: first, lastAsked: nil, now: first.addingTimeInterval(2.9 * day)))
        let asked = first.addingTimeInterval(3 * day)
        XCTAssertTrue(RatingRule.mayAsk(firstDay: first, lastAsked: nil, now: asked))
        XCTAssertFalse(RatingRule.mayAsk(firstDay: first, lastAsked: asked, now: asked.addingTimeInterval(119 * day)))
        XCTAssertTrue(RatingRule.mayAsk(firstDay: first, lastAsked: asked, now: asked.addingTimeInterval(120 * day)))
        let d = UserDefaults(suiteName: "t.\(UUID().uuidString)")!
        ChoicesStore(defaults: d).firstDay = first; ChoicesStore(defaults: d).askedForRating = asked
        XCTAssertEqual(ChoicesStore(defaults: d).firstDay, first); XCTAssertEqual(ChoicesStore(defaults: d).askedForRating, asked)
    }

    /// The old one-time purchase was never sold. A phone that tested it goes back to free.
    func testOldOneTimePurchaseIsNotPlus() {
        let d = UserDefaults(suiteName: "t.\(UUID().uuidString)")!
        d.set("lifetime", forKey: "plus")
        XCTAssertEqual(ChoicesStore(defaults: d).plus, .none)
    }
}

/// Runs only where the repository's Languages folder is next to the package.
final class ArabicTests: XCTestCase {
    private func library(_ locale: String) throws -> VerseLibrary {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../Languages/verses-ar.json").standardizedFileURL
        guard FileManager.default.fileExists(atPath: file.path) else { throw XCTSkip("No Languages folder here") }
        return VerseLibrary(translation: file, locale: Locale(identifier: locale))
    }

    func testEveryVerseIsArabicAndTurnsIntoEnglish() throws {
        let own = try library("ar_SA"), english = VerseLibrary(translation: nil)
        XCTAssertEqual(own.all.map(\.id), english.all.map(\.id))
        let latin = CharacterSet(charactersIn: "a"..."z").union(CharacterSet(charactersIn: "A"..."Z"))
        for (a, e) in zip(own.all, english.all) {
            XCTAssertNil((a.text(.kingJames) + a.short(.kingJames) + a.ref).rangeOfCharacter(from: latin), a.id)
            XCTAssertEqual(a.text(.worldEnglish), e.text(.worldEnglish))
            XCTAssertLessThanOrEqual(a.short(.kingJames).count, 92, a.id)
        }
    }

    /// iPhones in Saudi Arabia often use the Islamic calendar.
    func testTheIslamicCalendarGivesTheSameVerse() {
        let library = VerseLibrary(translation: nil)
        var islamic = Calendar(identifier: .islamicUmmAlQura), gregorian = Calendar(identifier: .gregorian)
        islamic.timeZone = TimeZone(identifier: "Asia/Riyadh")!
        gregorian.timeZone = islamic.timeZone
        for day in stride(from: 0.0, to: 400, by: 1) {
            let date = Date(timeIntervalSince1970: 1_798_000_000 + day * 86_400)
            XCTAssertEqual(library.verse(at: date, choices: Choices(), calendar: islamic).id,
                           library.verse(at: date, choices: Choices(), calendar: gregorian).id)
        }
    }

    func testDigitsFollowTheCountry() throws {
        XCTAssertEqual(try library("ar_SA").all.first { $0.id == "LUK 2:10" }?.ref, "لوقا ٢:١٠")
        XCTAssertEqual(try library("ar_AE").all.first { $0.id == "LUK 2:10" }?.ref, "لوقا 2:10")
        XCTAssertEqual("9:41".withDigits(of: Locale(identifier: "en_US")), "9:41")
    }
}

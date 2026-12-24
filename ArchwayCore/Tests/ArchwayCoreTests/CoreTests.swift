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
            XCTAssertEqual(lib.topics[t]?.count, 60, t.rawValue)
            XCTAssertEqual(Set(lib.topics[t]!.map(\.id)).count, 60, t.rawValue)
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
        XCTAssertEqual(c.inForce(.yearly), c); XCTAssertEqual(c.inForce(.lifetime), c)
        XCTAssertTrue(PlusState.hasEnded(from: .yearly, to: .none))
        XCTAssertFalse(PlusState.hasEnded(from: .yearly, to: .lifetime))
        XCTAssertFalse(PlusState.hasEnded(from: .none, to: .none))
    }

    func testStoreRoundTripAndOldData() throws {
        let d = UserDefaults(suiteName: "t.\(UUID().uuidString)")!
        let s = ChoicesStore(defaults: d)
        XCTAssertEqual(s.choices, Choices()); XCTAssertEqual(s.plus, .none)
        var c = topic(.thanks); c.reminderMinutes = 1234; c.finishedWelcome = true
        s.choices = c; s.plus = .lifetime
        XCTAssertEqual(s.choices, c); XCTAssertEqual(s.plus, .lifetime)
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
        // Every hour of one day, with every paid choice made but not paid for.
        let c = cal(); var ch = topic(.hope); ch.style = .gold; ch.reminderOn = true
        let free = ch.inForce(.none)
        let seen = Set((0..<24).map { lib.verse(at: date(2027, 5, 6, $0, 30), choices: free, calendar: c).id })
        XCTAssertEqual(seen.count, 1)
        XCTAssertEqual(free.style, .cobalt)
        XCTAssertFalse(free.reminderOn)
        XCTAssertEqual(Topic.allCases.count, 8); XCTAssertEqual(ArchStyle.allCases.count, 6)
    }
}

import ArchwayCore
import StoreKitTest
import SwiftUI
import XCTest
@testable import VerseArchway

@MainActor
final class PlusTests: XCTestCase {
    private var session: SKTestSession!
    private var store: ChoicesStore!

    override func setUp() async throws {
        session = try SKTestSession(configurationFileNamed: "Plus")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)
    }

    override func tearDown() async throws { session.clearTransactions() }

    private func waitFor(_ state: PlusState, _ model: AppModel) async throws {
        for _ in 0..<40 {
            await model.refreshPlus()
            if model.plus == state { return }
            try await Task.sleep(for: .milliseconds(250))
        }
        XCTFail("Plus is \(model.plus), not \(state)")
    }

    func testPricesLoad() async throws {
        let shop = Shop()
        await shop.load()
        XCTAssertEqual(shop.yearly?.displayPrice, "$19.99")
        XCTAssertEqual(shop.once?.displayPrice, "$39.99")
        XCTAssertEqual(shop.yearly?.subscription?.subscriptionPeriod.unit, .year)
        XCTAssertNil(shop.yearly?.subscription?.introductoryOffer)
    }

    func testBuyingYearlyTurnsOnTheTappedTopic() async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        model.pick(topic: .peace)
        XCTAssertTrue(model.showsPlus)
        XCTAssertNil(model.inForce.topic, "Nothing opens before paying")
        let outcome = await model.buy(try XCTUnwrap(model.shop.yearly))
        XCTAssertEqual(outcome, .bought)
        XCTAssertEqual(model.plus, .yearly)
        XCTAssertEqual(model.inForce.topic, .peace)
        XCTAssertTrue(model.inForce.everyThreeHours)
        XCTAssertEqual(store.plus, .yearly)
    }

    func testYearlyRunsOutThenChoicesRest() async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        model.pick(style: .rose)
        _ = await model.buy(try XCTUnwrap(model.shop.yearly))
        XCTAssertEqual(model.inForce.style, .rose)
        try session.disableAutoRenewForTransaction(identifier: XCTUnwrap(session.allTransactions().first).identifier)
        try session.expireSubscription(productIdentifier: PlusProduct.yearly)
        try await waitFor(.none, model)
        XCTAssertTrue(model.showsEnded)
        XCTAssertEqual(model.inForce.style, .cobalt)
        XCTAssertEqual(model.choices.style, .rose, "Kept for when they come back")
    }

    func testPayingOnceLastsAndRefundCloses() async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        _ = await model.buy(try XCTUnwrap(model.shop.once))
        XCTAssertEqual(model.plus, .lifetime)
        let again = AppModel(store: ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!))
        try await waitFor(.lifetime, again)
        try session.refundTransaction(identifier: XCTUnwrap(session.allTransactions().first).identifier)
        try await waitFor(.none, model)
        XCTAssertFalse(model.showsEnded, "The message is only for a yearly plan")
    }

    func testYearlyThenOnceIsLifetime() async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        _ = await model.buy(try XCTUnwrap(model.shop.yearly))
        _ = await model.buy(try XCTUnwrap(model.shop.once))
        XCTAssertEqual(model.plus, .lifetime)
    }

    func testFailedPaymentChangesNothing() async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        try await session.setSimulatedError(.generic(.unknown), forAPI: .purchase)
        model.pick(topic: .hope)
        let outcome = await model.buy(try XCTUnwrap(model.shop.yearly))
        XCTAssertEqual(outcome, .failed)
        XCTAssertEqual(model.plus, .none)
        XCTAssertNil(model.inForce.topic)
        try await session.setSimulatedError(nil, forAPI: .purchase)
    }
}

/// Draws the widgets at their real sizes so they can be looked at.
@MainActor
/// Checks every verse, in both Bibles, against the curve of the arch.
final class DoorTests: XCTestCase {
    private func check(_ text: String, _ opening: CGFloat, _ height: CGFloat, _ margin: CGFloat, _ sizes: ClosedRange<CGFloat>, bold: Bool, smallest: Double, _ place: String) {
        let t = VerseInDoor.fit(text, opening: opening, height: height, margin: margin, sizes: sizes, bold: bold)
        let font = UIFont(name: bold ? "Newsreader-SemiBold" : "Newsreader-Medium", size: t.size)!
        XCTAssertEqual(t.lines.joined(separator: " "), text, place)
        XCTAssertGreaterThanOrEqual(t.size, smallest, "\(place): \(text)")
        XCTAssertLessThanOrEqual(t.top + Double(t.lines.count) * t.lineHeight, height + 0.01, place)
        for (i, line) in t.lines.enumerated() {
            let depth = t.top + (Double(i) + 0.15) * t.lineHeight
            let room = DoorText.room(at: depth, opening: opening, margin: margin * 0.8)
            XCTAssertLessThanOrEqual((line as NSString).size(withAttributes: [.font: font]).width, room, "\(place): \(line)")
        }
    }

    func testNoVerseTouchesTheArch() {
        let smallPhone = DoorVerse.Plan(CGSize(width: 141, height: 141), large: false)
        let smallPhoneLarge = DoorVerse.Plan(CGSize(width: 292, height: 311), large: true)
        for verse in VerseLibrary.shared.all {
            for bible in Bible.allCases {
                let p = smallPhone, q = smallPhoneLarge
                check(verse.short(bible), p.opening, p.text, p.margin, p.sizes, bold: true, smallest: 10.5, "small")
                check(verse.text(bible), q.opening, q.text, q.margin, q.sizes, bold: false, smallest: 15, "large")
                check(verse.text(bible), ShareCard.opening, ShareCard.textHeight, ShareCard.margin, ShareCard.sizes, bold: false, smallest: 18, "share")
            }
        }
    }
}

@MainActor
final class PictureTests: XCTestCase {
    private func keep(_ name: String, _ view: some View) {
        let r = ImageRenderer(content: view)
        r.scale = 2
        guard let image = r.uiImage else { return XCTFail(name) }
        let a = XCTAttachment(image: image)
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }

    func testWidgetPictures() {
        let all = (1...366).map { day -> Verse in
            let d = Calendar.current.date(from: DateComponents(year: 2028, month: 1, day: day, hour: 12))!
            return VerseLibrary.shared.verse(at: d, choices: Choices())
        }
        let longest = all.max { $0.text(.kingJames).count < $1.text(.kingJames).count }!
        let longestShort = all.max { $0.short(.kingJames).count < $1.short(.kingJames).count }!
        let usual = all[358], psalm = all.first { $0.id == "PSA 23:1" }!
        let picks: [(Verse, ArchStyle)] = [(usual, .cobalt), (psalm, .coral), (longest, .olive), (longestShort, .night), (all[40], .rose), (all[200], .gold)]
        keep("widgets", VStack(spacing: 14) {
            ForEach(picks, id: \.1) { verse, style in
                let c = VerseContent(verse: verse, bible: .kingJames, style: style)
                HStack(alignment: .top, spacing: 14) {
                    DoorVerse(content: c, large: false).frame(width: 158, height: 158).clipShape(.rect(cornerRadius: 24))
                    MediumVerse(content: c).frame(width: 338, height: 158).clipShape(.rect(cornerRadius: 24))
                    MediumVerse(content: c, fullColor: false).frame(width: 338, height: 158).background(.gray).clipShape(.rect(cornerRadius: 24))
                    LockVerse(content: c).foregroundStyle(.white).frame(width: 160, height: 72).padding(8).background(.black)
                }
            }
        }.padding(20).background(Color(white: 0.9)))
        keep("widgets-large", HStack(spacing: 14) {
            ForEach(picks.prefix(4), id: \.1) { verse, style in
                DoorVerse(content: VerseContent(verse: verse, bible: .kingJames, style: style), large: true).frame(width: 338, height: 354).clipShape(.rect(cornerRadius: 24))
            }
        }.padding(20))
        keep("share", HStack(spacing: 14) {
            ForEach(picks.prefix(4), id: \.1) { verse, style in ShareCard(content: VerseContent(verse: verse, bible: .worldEnglish, style: style)) }
        })
        XCTAssertNotNil(VersePicture(VerseContent(verse: usual, bible: .kingJames, style: .cobalt)))
    }
}

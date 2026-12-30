import ArchwayCore
import StoreKit
import StoreKitTest
import XCTest
@testable import VerseArchway

/// Every line that decides whether Plus is open, for the monthly and the yearly plan.
@MainActor
final class PlanTests: StoreCase {
    /// The plan, its end and whether it renews, as Apple's list of purchases has them.
    func testWhatAppleSaysAboutEachPlan() async throws {
        for plan in Self.plans {
            let model = try await newPerson(), nothing = await PlusProduct.current()
            XCTAssertEqual(nothing.state, .none); XCTAssertNil(nothing.end); XCTAssertFalse(nothing.renews)
            let outcome = await model.buy(try product(plan.id, model)); XCTAssertEqual(outcome, .bought)
            let sold = try XCTUnwrap(session.allTransactions().first), bought = await PlusProduct.current()
            XCTAssertEqual(sold.productIdentifier, plan.id)
            XCTAssertEqual(bought.state, plan.state); XCTAssertEqual(model.plus, plan.state); XCTAssertEqual(store.plus, plan.state)
            XCTAssertTrue(bought.renews, plan.id)
            let end = try XCTUnwrap(bought.end, "\(plan.id) has no end"), paidUntil = try XCTUnwrap(sold.expirationDate)
            XCTAssertEqual(end.timeIntervalSince(paidUntil), 0, accuracy: 2, plan.id)

            try session.disableAutoRenewForTransaction(identifier: sold.identifier)
            var cancelled = await PlusProduct.current()
            for _ in 0..<40 where cancelled.renews { try await Task.sleep(for: .milliseconds(250)); cancelled = await PlusProduct.current() }
            XCTAssertFalse(cancelled.renews, plan.id); XCTAssertEqual(cancelled.state, plan.state, "Paid for until the end"); XCTAssertNotNil(cancelled.end)
        }
    }

    func testEachPlanOpensWhatWasTapped() async throws {
        for plan in Self.plans {
            for want in [Want.topic(.peace), .style(.rose), .day, .keep(VerseLibrary.shared.all[3]), .photo("p"), .nightReminder] {
                let model = try await newPerson(), before = model.choices
                model.openPlus(for: want); XCTAssertTrue(model.showsPlus)
                model.grantWant(); XCTAssertEqual(model.choices, before, "Nothing without Plus"); XCTAssertFalse(model.turnOnNightReminder)
                _ = await model.buy(try product(plan.id, model))
                var expected = before
                if case .topic(let topic) = want { expected.topic = topic }
                if case .style(let style) = want { expected.style = style; expected.dayLight = false }
                if want == .day { expected.followsDay = true }
                if case .keep(let verse) = want { expected.keptVerse = verse.id }
                if case .photo(let name) = want { expected.photo = name }
                XCTAssertEqual(model.choices, expected, "\(plan.id) \(want)"); XCTAssertEqual(model.inForce, expected)
                XCTAssertEqual(model.turnOnNightReminder, want == .nightReminder)
                model.choices.topic = .hope; model.choices.style = .gold; model.turnOnNightReminder = false
                model.grantWant()
                XCTAssertEqual(model.choices.topic, .hope, "Granted once"); XCTAssertEqual(model.choices.style, .gold); XCTAssertFalse(model.turnOnNightReminder)
            }
        }
    }

    /// Closing the page forgets the tap. Plus that is bought later must not change a topic nobody asked for then.
    func testAClosedPageForgetsTheTap() async throws {
        let model = try await newPerson()
        model.pick(topic: .peace); model.showsPlus = false; model.plusPageClosed()
        _ = await model.buy(try product(PlusProduct.monthly, model))
        XCTAssertTrue(model.plus.isActive); XCTAssertNil(model.choices.topic)
    }

    /// A purchase whose signature is wrong did not come from Apple.
    func testForgedPurchaseOpensNothing() async throws {
        for plan in Self.plans {
            let model = try await newPerson()
            try await session.setSimulatedError(.verification(.invalidSignature), forAPI: .verification)
            model.pick(topic: .peace)
            let outcome = await model.buy(try product(plan.id, model))
            XCTAssertEqual(outcome, .failed, plan.id); XCTAssertEqual(model.plus, .none); XCTAssertNil(model.choices.topic)
            await model.refreshPlus(); XCTAssertEqual(model.plus, .none, "\(plan.id) after looking again")
            try await session.setSimulatedError(nil, forAPI: .verification)
        }
    }

    /// Apple hands a purchase over again and again until the app says that it has it.
    func testEveryPurchaseIsFinished() async throws {
        func unfinished() async -> Int { var n = 0; for await _ in Transaction.unfinished { n += 1 }; return n }
        for plan in Self.plans {
            let model = try await newPerson()
            _ = await model.buy(try product(plan.id, model))
            var bought = await unfinished()
            // iOS 27.2 needs a moment to take the purchase off its list.
            for _ in 0..<40 where bought > 0 { try await Task.sleep(for: .milliseconds(250)); bought = await unfinished() }
            XCTAssertEqual(bought, 0, plan.id)

            let child = try await newPerson(), listening = Task { await child.listenForPurchases() }
            session.askToBuyEnabled = true
            defer { listening.cancel(); session.askToBuyEnabled = false }
            _ = await child.buy(try product(plan.id, child))
            try session.approveAskToBuyTransaction(identifier: XCTUnwrap(session.allTransactions().first).identifier)
            try await waitFor(plan.state, child)
            var left = await unfinished()
            for _ in 0..<40 where left > 0 { try await Task.sleep(for: .milliseconds(250)); left = await unfinished() }
            XCTAssertEqual(left, 0, "\(plan.id) after a parent approved")
        }
    }

    func testRestoreFindsEachPlanAndNothingElse() async throws {
        let nobody = try await newPerson(), empty = await nobody.restore()
        XCTAssertFalse(empty); XCTAssertEqual(nobody.plus, .none)
        for plan in Self.plans {
            let model = try await newPerson()
            _ = await model.buy(try product(plan.id, model))
            let phone = AppModel(store: ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!))
            let found = await phone.restore()
            XCTAssertTrue(found, plan.id); XCTAssertEqual(phone.plus, plan.state)
            try session.refundTransaction(identifier: XCTUnwrap(session.allTransactions().first).identifier)
            try await waitFor(.none, phone)
            let after = await phone.restore(); XCTAssertFalse(after, "\(plan.id) after a refund")
        }
    }
}

/// The app's own part, with made-up answers from Apple, so nothing here depends on the test store's timing.
@MainActor
final class LookTests: XCTestCase {
    private func newModel() -> AppModel { AppModel(store: ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)) }

    func testAnOpenAppLooksJustAfterTheEnd() async throws {
        for plan in [PlusState.monthly, .yearly] {
            let model = newModel(), end = Date.now.addingTimeInterval(1)
            model.askApple = { if Date.now < end { return (plan, end, false) }; return (.none, nil, false) }
            await model.refreshPlus(); XCTAssertEqual(model.plus, plan)
            for _ in 0..<40 where model.plus.isActive { try await Task.sleep(for: .milliseconds(250)) }
            XCTAssertEqual(model.plus, .none, "\(plan) stayed open"); XCTAssertTrue(model.showsEnded)
        }
    }

    /// The end moves with every renewal, so there has to be a next look after each look.
    func testItLooksAgainAfterARenewal() async throws {
        let model = newModel(), first = Date.now.addingTimeInterval(1), second = first.addingTimeInterval(5)
        model.askApple = {
            if Date.now < first { return (.yearly, first, true) }
            if Date.now < second { return (.yearly, second, false) }
            return (.none, nil, false)
        }
        await model.refreshPlus()
        try await Task.sleep(for: .seconds(5)); XCTAssertEqual(model.plus, .yearly); XCTAssertFalse(model.showsEnded)
        for _ in 0..<40 where model.plus.isActive { try await Task.sleep(for: .milliseconds(250)) }
        XCTAssertEqual(model.plus, .none)
    }

    func testALateRenewalIsNotAnEnd() async throws {
        let model = newModel(), end = Date.now.addingTimeInterval(1), renewed = end.addingTimeInterval(5), later = end.addingTimeInterval(3600)
        model.lateRenewalPause = .seconds(1)
        model.askApple = {
            if Date.now < end { return (.monthly, end, true) }
            if Date.now < renewed { return (.none, nil, false) }
            return (.monthly, later, true)
        }
        await model.refreshPlus()
        for _ in 0..<36 {
            XCTAssertEqual(model.plus, .monthly); XCTAssertFalse(model.showsEnded, "It said that Plus had ended")
            try await Task.sleep(for: .milliseconds(250))
        }
    }

    /// If the renewal never comes, the free app comes back all the same.
    func testARenewalThatNeverComesIsAnEnd() async throws {
        let model = newModel(), end = Date.now.addingTimeInterval(1)
        model.lateRenewalPause = .milliseconds(200)
        model.askApple = { if Date.now < end { return (.monthly, end, true) }; return (.none, nil, false) }
        await model.refreshPlus()
        for _ in 0..<40 where model.plus.isActive { try await Task.sleep(for: .milliseconds(250)) }
        XCTAssertEqual(model.plus, .none); XCTAssertTrue(model.showsEnded)
    }

    func testWhenTheNextLookIs() {
        let now = Date.now
        XCTAssertEqual(AppModel.wait(until: now.addingTimeInterval(100), from: now), 103, accuracy: 0.01)
        XCTAssertEqual(AppModel.wait(until: now.addingTimeInterval(-100), from: now), 60, "Days of grace: once a minute, not all the time")
    }

    /// Two looks at once: the older answer may take longer, and must not win.
    func testTheNewestAnswerWins() async {
        let model = newModel()
        var asked = 0
        model.askApple = {
            asked += 1
            if asked == 1 { try? await Task.sleep(for: .seconds(1)); return (.yearly, nil, false) }
            return (.none, nil, false)
        }
        let first = Task { await model.refreshPlus() }
        try? await Task.sleep(for: .milliseconds(200))
        await model.refreshPlus(); await first.value
        XCTAssertEqual(model.plus, .none)
    }

    /// Everything that changes with Plus, for each plan and each way it can change.
    func testEveryChangeOfPlus() {
        for plan in [PlusState.monthly, .yearly] {
            let store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!), model = AppModel(store: store)
            var told = 0
            model.reloadWidgets = { told += 1 }
            XCTAssertFalse(store.sawPlusPage)
            model.set(plus: .none); XCTAssertEqual(told, 0); XCTAssertFalse(model.showsEnded, "Never had Plus")
            model.set(plus: plan); XCTAssertEqual(store.plus, plan); XCTAssertTrue(store.sawPlusPage); XCTAssertEqual(told, 1)
            model.pick(topic: .peace); model.pick(style: .rose); XCTAssertFalse(model.showsPlus, "Both are paid for")
            XCTAssertEqual(model.inForce.topic, .peace); XCTAssertEqual(model.inForce.style, .rose)
            model.set(plus: plan == .monthly ? .yearly : .monthly); XCTAssertFalse(model.showsEnded, "Changing plans is not an end")
            model.set(plus: .none)
            XCTAssertEqual(store.plus, .none); XCTAssertTrue(model.showsEnded); XCTAssertNil(model.inForce.topic); XCTAssertEqual(model.inForce.style, .cobalt)
            model.pick(topic: .hope); XCTAssertTrue(model.showsPlus); model.showsPlus = false
            model.pick(style: .gold); XCTAssertTrue(model.showsPlus)
            XCTAssertEqual(model.choices.topic, .peace); XCTAssertEqual(model.choices.style, .rose)
        }
    }
}

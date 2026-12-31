import ArchwayCore
import StoreKit
import StoreKitTest
import SwiftUI
import UserNotifications
import WidgetKit
import XCTest
@testable import VerseArchway

@MainActor
class StoreCase: XCTestCase {
    var session: SKTestSession!
    var store: ChoicesStore!

    override func setUp() async throws {
        session = try SKTestSession(configurationFileNamed: "Plus")
        session.resetToDefaultState()
        session.disableDialogs = true
        try await startWithNothing()
        store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)
        try await skipWhereTheTestStoreIsEmpty()
    }

    private static var storeIsEmpty: Bool?

    /// On iOS 27.2 the simulated store gives no plans to tests that run inside the app (seen Dec 24, 2026), so every test here
    /// would fail for that reason alone. They are skipped only there, and run again by themselves once the store has plans.
    /// iOS 26 never skips: an empty store fails there. On iOS 27, HabitTests and WalkTests still buy on screen.
    private func skipWhereTheTestStoreIsEmpty() async throws {
        guard #available(iOS 27, *) else { return }
        if Self.storeIsEmpty == nil {
            var isEmpty = true
            for _ in 0..<20 where isEmpty {
                isEmpty = ((try? await Product.products(for: PlusProduct.all)) ?? []).isEmpty
                if isEmpty { try await Task.sleep(for: .milliseconds(500)) }
            }
            Self.storeIsEmpty = isEmpty
        }
        try XCTSkipIf(Self.storeIsEmpty == true, "The simulated App Store has no plans in this iOS version. Purchases are proven on iOS 26.")
    }

    override func tearDown() async throws { session.clearTransactions() }

    func waitFor(_ state: PlusState, _ model: AppModel, seconds: Int = 10) async throws {
        for _ in 0..<seconds * 4 {
            await model.refreshPlus()
            if model.plus == state { return }
            try await Task.sleep(for: .milliseconds(250))
        }
        XCTFail("Plus is \(model.plus), not \(state). The test store holds \(session.allTransactions().map(\.productIdentifier))")
    }

    /// What an earlier test bought can still be there for a moment after it was cleared.
    func startWithNothing() async throws {
        var empty = 0
        for _ in 0..<40 {
            session.clearTransactions()
            let left = await PlusProduct.currentState()
            // Three times in a row: once, on Dec 28, 2026, the month of the test before came back after it was cleared.
            empty = left == .none && session.allTransactions().isEmpty ? empty + 1 : 0
            if empty == 3 { return }
            try await Task.sleep(for: .milliseconds(250))
        }
        XCTFail("The test store still holds an older purchase")
    }

    static let plans: [(id: String, state: PlusState)] = [(PlusProduct.monthly, .monthly), (PlusProduct.yearly, .yearly)]
    func state(_ id: String) -> PlusState { id == PlusProduct.yearly ? .yearly : .monthly }
    func product(_ id: String, _ model: AppModel) throws -> Product { try XCTUnwrap(id == PlusProduct.yearly ? model.shop.yearly : model.shop.monthly) }

    /// Someone new, with the prices loaded and nothing bought.
    func newPerson() async throws -> AppModel {
        try await startWithNothing()
        store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)
        let model = AppModel(store: store)
        await model.shop.load()
        return model
    }
}

@MainActor
final class PlusTests: StoreCase {
    /// A tap on the widget after the plan ended while the app was closed: the saved answer is old, the iPhone's is not.
    func testATapOnTheWidgetAsksTheIPhoneAboutPlus() async throws {
        let folder = AppGroup.store, before = (folder.choices, folder.plus, folder.otherBibleUntil)
        defer { folder.choices = before.0; folder.plus = before.1; folder.otherBibleUntil = before.2 }
        var paid = Choices(); paid.topic = .peace
        folder.choices = paid; folder.plus = .yearly; folder.otherBibleUntil = nil
        // In the morning, because in the last three hours of a day a paid verse ends at midnight too.
        let today = Calendar.current.startOfDay(for: .now), morning = Calendar.current.date(bySettingHour: 10, minute: 0, second: 0, of: today)!
        await SwapBibleIntent.swap(at: morning)
        let midnight = Calendar.current.date(byAdding: .day, value: 1, to: today)
        XCTAssertEqual(folder.otherBibleUntil, midnight, "The free verse stays until midnight, and so does the other Bible")
    }

    func testPricesLoad() async throws {
        let shop = Shop()
        await shop.load()
        XCTAssertEqual(shop.yearly?.displayPrice, "$19.99")
        XCTAssertEqual(shop.monthly?.displayPrice, "$4.99")
        XCTAssertEqual(shop.yearly?.subscription?.subscriptionPeriod.unit, .year)
        XCTAssertEqual(shop.monthly?.subscription?.subscriptionPeriod.unit, .month)
        XCTAssertNil(shop.yearly?.subscription?.introductoryOffer); XCTAssertNil(shop.monthly?.subscription?.introductoryOffer)
        XCTAssertNotNil(shop.monthly?.subscription)
        XCTAssertEqual(shop.monthly?.subscription?.subscriptionGroupID, shop.yearly?.subscription?.subscriptionGroupID, "Never both at once")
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

    /// Widgets are drawn while the app is closed, so what the app saved about Plus can be old. Nothing here refreshes the model.
    func testWidgetsNoticeByThemselvesThatPlusEnded_Monthly() async throws { try await widgetsNoticeByThemselvesThatPlusEnded(PlusProduct.monthly) }
    func testWidgetsNoticeByThemselvesThatPlusEnded_Yearly() async throws { try await widgetsNoticeByThemselvesThatPlusEnded(PlusProduct.yearly) }

    private func widgetsNoticeByThemselvesThatPlusEnded(_ plan: String) async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        _ = await model.buy(try product(plan, model))
        model.choices.topic = .peace; model.choices.style = .rose
        XCTAssertEqual(store.plus, state(plan))
        let widget = VerseProvider(store: store)
        let paid = await widget.timeline().entries, picture = await widget.snapshot()
        let policy = await widget.timeline().policy
        XCTAssertEqual(policy, .after(paid[1].date), "Asks about Plus again at the next change")
        XCTAssertEqual(widget.preview().content, picture.content, "The list of widgets shows the paid look too")
        XCTAssertEqual(paid.count, 17); XCTAssertEqual(paid[0].content.style, .rose); XCTAssertEqual(picture.content.style, .rose)

        try session.refundTransaction(identifier: XCTUnwrap(session.allTransactions().first).identifier)
        for _ in 0..<40 where await PlusProduct.currentState().isActive { try await Task.sleep(for: .milliseconds(250)) }
        XCTAssertEqual(store.plus, state(plan), "The app was not opened, so its own answer is old")
        let free = VerseProvider(store: ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)).entries(plus: .none)
        let ended = await widget.timeline().entries, endedPicture = await widget.snapshot()
        XCTAssertEqual(ended.count, 4, "One verse a day")
        XCTAssertEqual(ended.map(\.content.verse), free.map(\.content.verse)); XCTAssertTrue(ended.allSatisfy { $0.content.style == .cobalt })
        XCTAssertEqual(endedPicture.content.verse, free[0].content.verse); XCTAssertEqual(endedPicture.content.style, .cobalt)
    }

    /// The other way round: bought on another phone, and the app here was not opened since.
    func testWidgetsNoticeByThemselvesThatPlusBegan_Monthly() async throws { try await widgetsNoticeByThemselvesThatPlusBegan(PlusProduct.monthly) }
    func testWidgetsNoticeByThemselvesThatPlusBegan_Yearly() async throws { try await widgetsNoticeByThemselvesThatPlusBegan(PlusProduct.yearly) }

    private func widgetsNoticeByThemselvesThatPlusBegan(_ plan: String) async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        _ = await model.buy(try product(plan, model))
        model.choices.style = .rose
        store.plus = .none
        let entries = await VerseProvider(store: store).timeline().entries
        XCTAssertEqual(entries[0].content.style, .rose)
    }

    func testRefundCloses_Monthly() async throws { try await refundCloses(PlusProduct.monthly) }
    func testRefundCloses_Yearly() async throws { try await refundCloses(PlusProduct.yearly) }

    private func refundCloses(_ plan: String) async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        model.pick(topic: .peace)
        _ = await model.buy(try product(plan, model))
        XCTAssertEqual(model.plus, state(plan))
        try session.refundTransaction(identifier: XCTUnwrap(session.allTransactions().first).identifier)
        try await waitFor(.none, model)
        XCTAssertNil(model.inForce.topic)
        XCTAssertEqual(model.choices.topic, .peace)
    }

    /// A new phone, or the app deleted and installed again.
    func testPlusComesBackOnANewPhone_Monthly() async throws { try await plusComesBackOnANewPhone(PlusProduct.monthly) }
    func testPlusComesBackOnANewPhone_Yearly() async throws { try await plusComesBackOnANewPhone(PlusProduct.yearly) }

    private func plusComesBackOnANewPhone(_ plan: String) async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        _ = await model.buy(try product(plan, model))
        let again = AppModel(store: ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!))
        XCTAssertEqual(again.plus, .none)
        try await waitFor(state(plan), again)
        XCTAssertFalse(again.showsEnded)
    }

    /// Cancelled, but the month is paid for.
    /// The month really runs out here, in 30 seconds. On iOS 27.2 an open app does not notice a monthly plan that the test store ends by command.
    func testCancelledPlanLastsUntilItsEnd_Monthly() async throws { try await cancelledPlanLastsUntilItsEnd(PlusProduct.monthly) }
    func testCancelledPlanLastsUntilItsEnd_Yearly() async throws { try await cancelledPlanLastsUntilItsEnd(PlusProduct.yearly) }

    private func cancelledPlanLastsUntilItsEnd(_ plan: String) async throws {
        session.timeRate = .oneRenewalEveryThirtySeconds
        defer { session.timeRate = .realTime }
        let model = AppModel(store: store)
        await model.shop.load()
        _ = await model.buy(try product(plan, model))
        try session.disableAutoRenewForTransaction(identifier: XCTUnwrap(session.allTransactions().first).identifier)
        try await Task.sleep(for: .seconds(1))
        await model.refreshPlus()
        XCTAssertEqual(model.plus, state(plan))
        try await waitFor(.none, model, seconds: 60)
        XCTAssertFalse(model.paymentFailed)
        let again = await model.buy(try product(plan, model))
        XCTAssertEqual(again, .bought); XCTAssertEqual(model.plus, state(plan), "Can come back after the plan ended")
    }

    /// The app stays open when the paid month runs out. Apple sends no news then, and nothing here asks the model to look.
    func testAnOpenAppNoticesTheEndByItself_Monthly() async throws { try await anOpenAppNoticesTheEndByItself(PlusProduct.monthly) }
    func testAnOpenAppNoticesTheEndByItself_Yearly() async throws { try await anOpenAppNoticesTheEndByItself(PlusProduct.yearly) }

    private func anOpenAppNoticesTheEndByItself(_ plan: String) async throws {
        session.timeRate = .oneRenewalEveryThirtySeconds
        defer { session.timeRate = .realTime }
        let model = AppModel(store: store)
        await model.shop.load()
        model.pick(topic: .peace)
        _ = await model.buy(try product(plan, model))
        try session.disableAutoRenewForTransaction(identifier: XCTUnwrap(session.allTransactions().first).identifier)
        XCTAssertEqual(model.plus, state(plan))
        // The plan was going to renew when the app last looked, so it gives it a minute more.
        for _ in 0..<480 where model.plus.isActive { try await Task.sleep(for: .milliseconds(250)) }
        XCTAssertEqual(model.plus, .none); XCTAssertTrue(model.showsEnded); XCTAssertNil(model.inForce.topic); XCTAssertEqual(store.plus, .none)
    }

    /// The same, but the plan renews: an open app must not say that Plus has ended.
    func testAnOpenAppStaysOnPlusThroughARenewal_Monthly() async throws { try await anOpenAppStaysOnPlusThroughARenewal(PlusProduct.monthly) }
    func testAnOpenAppStaysOnPlusThroughARenewal_Yearly() async throws { try await anOpenAppStaysOnPlusThroughARenewal(PlusProduct.yearly) }

    private func anOpenAppStaysOnPlusThroughARenewal(_ plan: String) async throws {
        session.timeRate = .oneRenewalEveryThirtySeconds
        defer { session.timeRate = .realTime }
        let model = AppModel(store: store)
        await model.shop.load()
        _ = await model.buy(try product(plan, model))
        // In some runs the iOS 27.2 test store sells one month and never renews it. Then the plan really is over.
        func neverRenewed() -> Bool { if #available(iOS 27, *) { return !model.plus.isActive && session.allTransactions().count == 1 } else { return false } }
        for second in 0..<110 {
            if neverRenewed() { throw XCTSkip("The test store did not renew the plan, so this is NOT tested here.") }
            XCTAssertEqual(model.plus, state(plan), "After \(second) seconds")
            if !model.plus.isActive {
                // What the test store holds, and what the iPhone tells the app, to see which of the two is behind.
                for t in session.allTransactions() { print("AUDIT| store: \(t.identifier) from \(t.purchaseDate) to \(String(describing: t.expirationDate)), now \(Date.now)") }
                for await t in Transaction.currentEntitlements { print("AUDIT| iPhone: \(t)") }
                break
            }
            try await Task.sleep(for: .seconds(1))
        }
        XCTAssertFalse(model.showsEnded)
        XCTAssertGreaterThan(session.allTransactions().count, 1, "It did renew")
    }

    /// Changing plans on Apple's page. Plus must stay on throughout, with only one plan running.
    func testSwitchingFromMonthlyToYearly() async throws { try await switchPlan(PlusProduct.monthly, PlusProduct.yearly, .yearly) }
    func testSwitchingFromYearlyToMonthly() async throws { try await switchPlan(PlusProduct.yearly, PlusProduct.monthly, .monthly) }

    private func switchPlan(_ first: String, _ second: String, _ state: PlusState) async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        model.pick(topic: .hope)
        _ = await model.buy(try XCTUnwrap(first == PlusProduct.monthly ? model.shop.monthly : model.shop.yearly))
        _ = try await session.buyProduct(identifier: second)
        await model.refreshPlus()
        XCTAssertTrue(model.plus.isActive)
        if model.plus != state { try session.forceRenewalOfSubscription(productIdentifier: first) }
        try await waitFor(state, model)
        XCTAssertEqual(model.inForce.topic, .hope)
        XCTAssertFalse(model.showsEnded, "Switching is not an ending")
        var running: [String] = []
        for _ in 0..<20 {
            running = []
            for await case .verified(let t) in Transaction.currentEntitlements { running.append("\(t.productID) upgraded: \(t.isUpgraded)") }
            if running.count == 1 { break }
            try await Task.sleep(for: .milliseconds(500))
        }
        XCTAssertEqual(running.count, 1, "\(running)")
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

    func testCancellingChangesNothing() async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        try await session.setSimulatedError(.generic(.userCancelled), forAPI: .purchase)
        model.pick(style: .gold)
        let outcome = await model.buy(try XCTUnwrap(model.shop.yearly))
        XCTAssertEqual(outcome, .cancelled)
        XCTAssertEqual(model.plus, .none)
        XCTAssertTrue(model.showsPlus, "Stays on the page they were reading")
        try await session.setSimulatedError(nil, forAPI: .purchase)
    }

    /// A child buys and a parent approves later.
    func testParentApproves_Monthly() async throws { try await parentApproves(PlusProduct.monthly) }
    func testParentApproves_Yearly() async throws { try await parentApproves(PlusProduct.yearly) }

    private func parentApproves(_ plan: String) async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        let listening = Task { await model.listenForPurchases() }
        defer { listening.cancel(); session.askToBuyEnabled = false }
        session.askToBuyEnabled = true
        model.pick(topic: .love)
        let outcome = await model.buy(try product(plan, model))
        XCTAssertEqual(outcome, .waiting)
        XCTAssertEqual(model.plus, .none)
        XCTAssertNil(model.inForce.topic, "Nothing opens before the parent says yes")
        try session.approveAskToBuyTransaction(identifier: XCTUnwrap(session.allTransactions().first).identifier)
        for _ in 0..<40 where model.plus != state(plan) { try await Task.sleep(for: .milliseconds(250)) }
        let itself = model.plus
        await model.refreshPlus()
        XCTAssertEqual(itself, state(plan), "Opens by itself. After looking again: \(model.plus)")
        XCTAssertEqual(model.inForce.topic, .love)
        XCTAssertFalse(model.showsPlus)
    }

    /// The same when Apple's news never arrives: nothing listens for it here.
    func testParentApprovesWithoutNews_Monthly() async throws { try await parentApprovesWithoutNews(PlusProduct.monthly) }
    func testParentApprovesWithoutNews_Yearly() async throws { try await parentApprovesWithoutNews(PlusProduct.yearly) }

    private func parentApprovesWithoutNews(_ plan: String) async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        defer { session.askToBuyEnabled = false }
        session.askToBuyEnabled = true
        model.pick(topic: .love)
        let outcome = await model.buy(try product(plan, model))
        XCTAssertEqual(outcome, .waiting)
        try session.approveAskToBuyTransaction(identifier: XCTUnwrap(session.allTransactions().first).identifier)
        for _ in 0..<60 where model.plus != state(plan) { try await Task.sleep(for: .milliseconds(250)) }
        if model.plus != state(plan) {
            // Seen once, on Dec 28, 2026. This tells whether Apple's list or the app was late.
            var listed: [String] = []
            for await case .verified(let t) in Transaction.currentEntitlements { listed.append("\(t.productID) state \(await t.subscriptionStatus?.state.rawValue ?? -1)") }
            print("AUDIT| approved but not open. Test store: \(session.allTransactions().map { "\($0.productIdentifier) \($0.state.rawValue)" }), Apple's list: \(listed)")
        }
        XCTAssertEqual(model.plus, state(plan)); XCTAssertEqual(model.inForce.topic, .love); XCTAssertFalse(model.showsPlus)
    }

    func testParentDeclines_Monthly() async throws { try await parentDeclines(PlusProduct.monthly) }
    func testParentDeclines_Yearly() async throws { try await parentDeclines(PlusProduct.yearly) }

    private func parentDeclines(_ plan: String) async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        defer { session.askToBuyEnabled = false }
        session.askToBuyEnabled = true
        let outcome = await model.buy(try product(plan, model))
        XCTAssertEqual(outcome, .waiting)
        try session.declineAskToBuyTransaction(identifier: XCTUnwrap(session.allTransactions().first).identifier)
        try await Task.sleep(for: .seconds(1))
        await model.refreshPlus()
        XCTAssertEqual(model.plus, .none)
    }

    /// Apple stops the purchase to ask for something, such as new terms, and it finishes later.
    func testInterruptedPurchaseFinishesOnce_Monthly() async throws { try await interruptedPurchaseFinishesOnce(PlusProduct.monthly) }
    func testInterruptedPurchaseFinishesOnce_Yearly() async throws { try await interruptedPurchaseFinishesOnce(PlusProduct.yearly) }

    private func interruptedPurchaseFinishesOnce(_ plan: String) async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        let listening = Task { await model.listenForPurchases() }
        defer { listening.cancel(); session.interruptedPurchasesEnabled = false }
        session.interruptedPurchasesEnabled = true
        let outcome = await model.buy(try product(plan, model))
        XCTAssertNotEqual(outcome, .bought)
        XCTAssertEqual(model.plus, .none)
        session.interruptedPurchasesEnabled = false
        try session.resolveIssueForTransaction(identifier: XCTUnwrap(session.allTransactions().first).identifier)
        for _ in 0..<160 where model.plus != state(plan) { try await Task.sleep(for: .milliseconds(250)) }
        let itself = model.plus
        await model.refreshPlus()
        XCTAssertEqual(itself, state(plan), "After looking again: \(model.plus)")
        XCTAssertEqual(session.allTransactions().filter { $0.state == .purchased }.count, 1, "Paid once")
    }

    func testRenewalKeepsPlus_Monthly() async throws { try await renewalKeepsPlus(PlusProduct.monthly) }
    func testRenewalKeepsPlus_Yearly() async throws { try await renewalKeepsPlus(PlusProduct.yearly) }

    private func renewalKeepsPlus(_ plan: String) async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        _ = await model.buy(try product(plan, model))
        try session.forceRenewalOfSubscription(productIdentifier: plan)
        try await Task.sleep(for: .seconds(1))
        await model.refreshPlus()
        XCTAssertEqual(model.plus, state(plan))
        XCTAssertFalse(model.showsEnded)
    }

    /// The card is refused at renewal, then fixed.
    func testRefusedCardAtRenewal_Monthly() async throws { try await refusedCardAtRenewal(PlusProduct.monthly) }
    func testRefusedCardAtRenewal_Yearly() async throws { try await refusedCardAtRenewal(PlusProduct.yearly) }

    private func refusedCardAtRenewal(_ plan: String) async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        model.pick(topic: .hope)
        _ = await model.buy(try product(plan, model))
        session.billingGracePeriodIsEnabled = false
        session.shouldEnterBillingRetryOnRenewal = true
        defer { session.shouldEnterBillingRetryOnRenewal = false }
        try session.forceRenewalOfSubscription(productIdentifier: plan)
        try await waitFor(.none, model)
        XCTAssertNil(model.inForce.topic)
        XCTAssertEqual(model.choices.topic, .hope, "Kept for when the card works again")
        XCTAssertTrue(model.paymentFailed, "The message points to the payment, not to buying again")
        session.shouldEnterBillingRetryOnRenewal = false
        let stuck = try XCTUnwrap(session.allTransactions().first { $0.hasPurchaseIssue } ?? session.allTransactions().last)
        try session.resolveIssueForTransaction(identifier: stuck.identifier)
        try await waitFor(state(plan), model)
        XCTAssertEqual(model.inForce.topic, .hope)
        XCTAssertFalse(model.paymentFailed)
    }

    /// With Apple's grace period on, a refused card does not close Plus right away.
    func testGracePeriodKeepsPlus_Monthly() async throws { try await gracePeriodKeepsPlus(PlusProduct.monthly) }
    func testGracePeriodKeepsPlus_Yearly() async throws { try await gracePeriodKeepsPlus(PlusProduct.yearly) }

    private func gracePeriodKeepsPlus(_ plan: String) async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        _ = await model.buy(try product(plan, model))
        session.billingGracePeriodIsEnabled = true
        session.shouldEnterBillingRetryOnRenewal = true
        defer { session.billingGracePeriodIsEnabled = false; session.shouldEnterBillingRetryOnRenewal = false }
        try session.forceRenewalOfSubscription(productIdentifier: plan)
        try await Task.sleep(for: .seconds(1))
        await model.refreshPlus()
        XCTAssertEqual(model.plus, state(plan))
    }

    private func shouldShow(_ store: ChoicesStore, widget: Bool = true, _ change: @MainActor (AppModel) -> Void = { _ in }) async -> Bool {
        let model = AppModel(store: store)
        model.widgetIsAdded = { widget }
        change(model)
        return await model.shouldShowPlusOnce()
    }

    func testPlusPageOpensByItselfAtTheRightTimeOnly() async throws {
        func new() -> ChoicesStore { ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!) }
        var shown = await shouldShow(new(), widget: false); XCTAssertFalse(shown, "No widget yet")
        shown = await shouldShow(new()) { $0.justFinishedWelcome = true }; XCTAssertFalse(shown, "Still in the first setup")
        shown = await shouldShow(new()) { $0.pick(topic: .hope); $0.showsPlus = false }; XCTAssertFalse(shown, "Saw it by tapping a topic")
        let one = new()
        shown = await shouldShow(one); XCTAssertTrue(shown)
        AppModel(store: one).openPlus()
        shown = await shouldShow(one); XCTAssertFalse(shown, "Once ever")

        shown = await shouldShow(new()) { $0.showsEnded = true }; XCTAssertFalse(shown, "Not on top of the message that Plus ended")

        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        let two = new()
        shown = await shouldShow(two); XCTAssertFalse(shown, "No prices")
        try await session.setSimulatedError(nil, forAPI: .loadProducts)
        shown = await shouldShow(two); XCTAssertTrue(shown, "Its turn is not used up")

        let payer = AppModel(store: store)
        await payer.shop.load()
        _ = await payer.buy(try XCTUnwrap(payer.shop.yearly))
        shown = await shouldShow(new()); XCTAssertFalse(shown, "Has Plus")
        try session.refundTransaction(identifier: XCTUnwrap(session.allTransactions().first).identifier)
        try await waitFor(.none, payer)
        payer.showsEnded = false; payer.widgetIsAdded = { true }
        shown = await payer.shouldShowPlusOnce(); XCTAssertFalse(shown, "Had Plus")
    }

    func testStoreOutOfReach() async throws {
        let model = AppModel(store: store)
        await model.shop.load()
        _ = await model.buy(try XCTUnwrap(model.shop.monthly))
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        let shop = Shop()
        await shop.load()
        XCTAssertFalse(shop.isReady)
        XCTAssertFalse(shop.isLoading, "Shows Try again, not an endless spinner")
        let again = AppModel(store: store)
        await again.refreshPlus()
        XCTAssertEqual(again.plus, .monthly, "Whoever paid keeps Plus with no internet")
        try await session.setSimulatedError(nil, forAPI: .loadProducts)
        await shop.load()
        XCTAssertTrue(shop.isReady)
    }
}

/// Rules of the app that need no App Store, so they run on every iOS version.
@MainActor
final class ModelTests: XCTestCase {
    /// Turning the reminder on waits for this answer. In the iOS 27.2 simulator it can take minutes, and the switch got stuck.
    func testNobodyWaitsLongForTheNotificationAnswer() async {
        let start = Date.now
        let permission = await Reminders.permission()
        print("MEMORY| notification answer: \(permission.map { "\($0.rawValue)" } ?? "none") after \(Date.now.timeIntervalSince(start)) seconds")
        XCTAssertLessThan(Date.now.timeIntervalSince(start), 6)
    }

    /// Everything a person paid for, looked at in every place it reaches, before and after Plus ends.
    func testNothingPaidStaysAfterPlusEnds() async throws {
        func fresh() -> ChoicesStore { ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!) }
        let store = fresh(), model = AppModel(store: store), nobody = AppModel(store: fresh())
        var planned: Choices?, told: [(plus: PlusState, choices: Choices)] = []
        model.schedule = { planned = $0 }
        // What the widgets would find in the shared folder at the moment they are told to look.
        model.reloadWidgets = { told.append((store.plus, store.choices)) }
        model.set(plus: .yearly)
        var paid = model.choices
        paid.topic = .peace; paid.everyThreeHours = true; paid.style = .rose; paid.reminderOn = true; paid.reminderMinutes = 8 * 60 + 45; paid.photo = "p"
        model.choices = paid
        let verse = model.content(at: .now).verse
        let widget = VerseProvider(store: store)
        XCTAssertEqual(told.last?.plus, .yearly); XCTAssertEqual(told.last?.choices, paid, "Saved before the widgets look")

        told = []
        await model.scheduling?.value
        var daily = paid; daily.topic = nil
        let titles = Reminders.requests(try XCTUnwrap(planned)).map(\.content.title)
        XCTAssertEqual(titles, ReminderPlan.items(from: .now, choices: paid).map(\.title)); XCTAssertEqual(titles.count, 60)
        XCTAssertNotEqual(titles, ReminderPlan.items(from: .now, choices: daily).map(\.title), "Reminders carry the paid topic")
        XCTAssertEqual(widget.entries(plus: .yearly).count, 17); XCTAssertEqual(widget.entries(plus: .yearly)[0].content.style, .rose)
        XCTAssertEqual(model.content(of: verse).style, .rose)

        model.set(plus: .none)
        XCTAssertEqual(told.map(\.plus), [.none], "The widgets are told once, after the end was saved")
        XCTAssertEqual(store.plus, .none); XCTAssertEqual(store.choices, paid)
        model.swapBible(at: .now); XCTAssertEqual(told.count, 2, "A tap on the verse reaches the widgets")
        model.swapBible(at: .now)
        await model.scheduling?.value
        XCTAssertEqual(Reminders.requests(try XCTUnwrap(planned)).map(\.content.title), ReminderPlan.items(from: .now, choices: daily).map(\.title), "The free reminder goes on with the free verse")
        XCTAssertEqual(planned?.topic, nil); XCTAssertEqual(planned, model.inForce)
        XCTAssertTrue(model.reminderIsOn); XCTAssertNil(model.content(of: verse).photo)
        let free = nobody.content(at: .now)
        for (place, content) in [("Today", model.content(at: .now)), ("widget", widget.entries(plus: .none)[0].content)] {
            XCTAssertEqual(content.verse, free.verse, place); XCTAssertEqual(content.style, free.style, place)
        }
        XCTAssertEqual(widget.entries(plus: .none).count, 4, "One verse a day")
        XCTAssertEqual(model.content(of: verse).style, .cobalt, "The picture of a saved verse")
        XCTAssertEqual(model.choices, paid, "Saved for when they come back")
    }

    /// A change that comes while the last one is still being planned waits for it, or the older plan could finish last.
    func testRemindersArePlannedOneAtATime() async throws {
        let model = AppModel(store: ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!))
        var steps: [String] = []
        model.schedule = { choices in
            let name = choices.nightReminderOn ? "paid" : "free"
            steps.append("\(name) begins")
            // Slow, and like handing something to the iPhone it can't be broken off halfway.
            await withCheckedContinuation { done in DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { done.resume() } }
            steps.append("\(name) ends")
        }
        model.set(plus: .yearly); await model.scheduling?.value; steps = []
        model.choices.nightReminderOn = true
        for _ in 0..<100 where steps.isEmpty { try await Task.sleep(for: .milliseconds(20)) }
        model.set(plus: .none)
        try await Task.sleep(for: .seconds(2))
        XCTAssertEqual(steps, ["paid begins", "paid ends", "free begins", "free ends"])
    }

    /// Every widget, drawn after Plus ended, must look exactly like the widget of someone who never paid.
    func testWidgetsAreDrawnLikeFreeOnesAfterPlusEnds() throws {
        // The real shared folder still holds everything that was picked, as it does on the phone of someone who had Plus.
        let folder = AppGroup.store, before = (folder.choices, folder.plus)
        defer { folder.choices = before.0; folder.plus = before.1 }
        var paid = Choices(); paid.topic = .peace; paid.style = .rose
        folder.choices = paid; folder.plus = .yearly
        let nobody = VerseProvider(store: ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!))
        let free = nobody.entries(plus: .none)[0], ended = VerseProvider().entries(plus: .none)[0], withPlus = VerseProvider().entries(plus: .yearly)[0]
        XCTAssertEqual(ended.content, free.content)
        func picture(_ entry: VerseEntry, _ family: WidgetFamily, _ size: CGSize) throws -> Data {
            let view = WidgetDrawing(entry: entry, family: family, fullColor: true).foregroundStyle(.white)
                .frame(width: size.width, height: size.height).background(WidgetDrawing.wall(entry))
            return try XCTUnwrap(ImageRenderer(content: view).uiImage?.pngData())
        }
        let sizes: [(WidgetFamily, CGSize)] = [(.systemSmall, CGSize(width: 158, height: 158)), (.systemMedium, CGSize(width: 338, height: 158)),
                                               (.systemLarge, CGSize(width: 338, height: 354)), (.accessoryRectangular, CGSize(width: 160, height: 72)),
                                               (.accessoryInline, CGSize(width: 260, height: 24))]
        for (family, size) in sizes {
            // Drawn for someone free while the folder is empty, so that nothing paid can reach this one.
            folder.choices = Choices(); folder.plus = .none
            let want = try picture(free, family, size)
            folder.choices = paid; folder.plus = .yearly
            XCTAssertEqual(try picture(ended, family, size), want, "\(family)")
            XCTAssertNotEqual(try picture(withPlus, family, size), want, "\(family) with Plus looks different")
        }
    }

    /// The picture that is sent, not only the one on the page.
    func testSentPictureHasTheStyleOfItsVerse() throws {
        let verse = VerseLibrary.shared.verse(at: .now, choices: Choices())
        for style in ArchStyle.allCases {
            let picture = try XCTUnwrap(VersePicture(VerseContent(verse: verse, bible: .kingJames, style: style)))
            let image = try XCTUnwrap(UIImage(data: picture.png)?.cgImage)
            var px = [UInt8](repeating: 0, count: 4)
            px.withUnsafeMutableBytes {
                let context = CGContext(data: $0.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                // The top left corner is plain wall.
                context?.draw(image, in: CGRect(x: -9, y: 10 - image.height, width: image.width, height: image.height))
            }
            var wall: (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
            UIColor(ArchColors.of(style).walls[0]).getRed(&wall.0, green: &wall.1, blue: &wall.2, alpha: &wall.3)
            for (got, want) in zip(px, [wall.0, wall.1, wall.2]) { XCTAssertEqual(Double(got), Double(want * 255), accuracy: 6, style.rawValue) }
        }
    }

    /// iOS may close the app after it noticed the end and before anyone saw the message.
    func testTheMessageThatPlusEndedWaitsUntilItIsRead() {
        let store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!), first = AppModel(store: store)
        first.set(plus: .yearly); XCTAssertFalse(AppModel(store: store).showsEnded)
        first.set(plus: .none); XCTAssertTrue(first.showsEnded)
        let second = AppModel(store: store); XCTAssertTrue(second.showsEnded, "Nobody has read it yet")
        second.showsEnded = false; XCTAssertFalse(AppModel(store: store).showsEnded, "Read once is enough")
        second.set(plus: .monthly); second.set(plus: .none); second.set(plus: .monthly)
        XCTAssertFalse(second.showsEnded, "Has Plus again"); XCTAssertFalse(AppModel(store: store).showsEnded)
    }

    func testPaidChoicesOpenThePlusPageInstead() {
        let model = AppModel(store: ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)), before = model.choices
        for topic in Topic.allCases { model.showsPlus = false; model.pick(topic: topic); XCTAssertTrue(model.showsPlus, topic.rawValue) }
        for style in ArchStyle.allCases where style != .cobalt { model.showsPlus = false; model.pick(style: style); XCTAssertTrue(model.showsPlus, style.rawValue) }
        XCTAssertEqual(model.choices, before)
    }

    /// The app, the widgets and the reminders of three people who have picked nothing since, at every hour of a day.
    func testThreePeopleAllDay() async {
        let day = Calendar.current.startOfDay(for: .now), library = VerseLibrary.shared
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: day)!
        for bible in Bible.allCases {
            for three in [true, false] {
                var paid = Choices(); paid.bible = bible; paid.topic = .grief; paid.everyThreeHours = three; paid.style = .rose; paid.reminderOn = true
                var new = Choices(); new.bible = bible
                for (who, saved, plus) in [("never paid", new, PlusState.none), ("monthly", paid, .monthly), ("yearly", paid, .yearly), ("ended", paid, .none)] {
                    let store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)
                    store.choices = saved; store.plus = plus
                    let model = AppModel(store: store), widget = VerseProvider(store: store), has = plus != .none
                    var planned: Choices?
                    model.schedule = { planned = $0 }
                    // Written out here, not asked from the app.
                    var must = Choices(); must.bible = bible
                    if has { must = saved } else { must.reminderOn = saved.reminderOn }
                    XCTAssertEqual(model.inForce.topic, must.topic, who); XCTAssertEqual(model.inForce.style, must.style, who); XCTAssertEqual(model.reminderIsOn, saved.reminderOn, who)
                    for hour in 0..<24 {
                        let now = Calendar.current.date(bySettingHour: hour, minute: 10, second: 0, of: day)!, at = "\(who), \(bible), \(three), \(hour):10"
                        let verse = library.verse(at: now, choices: must)
                        XCTAssertEqual(model.content(at: now), VerseContent(verse: verse, bible: bible, style: must.style), at)
                        XCTAssertEqual(model.content(of: verse), VerseContent(verse: verse, bible: bible, style: must.style), at)
                        model.swapBible(at: now)
                        let next = has && three ? Calendar.current.date(byAdding: .hour, value: 3 - hour % 3, to: now)!.addingTimeInterval(-600) : tomorrow
                        XCTAssertEqual(model.otherBibleUntil, next, "\(at): how long the other Bible stays")
                        XCTAssertEqual(model.content(at: next.addingTimeInterval(-1)).bible, bible.other, at); XCTAssertEqual(model.content(at: next).bible, bible, at)
                        model.swapBible(at: now); XCTAssertNil(model.otherBibleUntil, at)
                    }
                    let entries = widget.entries(plus: plus), start = entries[0].date
                    XCTAssertEqual(entries.count, has && three ? 17 : 4, who)
                    for (i, entry) in entries.enumerated() {
                        XCTAssertEqual(entry.content, VerseContent(verse: library.verse(at: entry.date, choices: must), bible: bible, style: must.style), "\(who), widget \(i)")
                        if i > 0 {
                            let hour = Calendar.current.component(.hour, from: entry.date)
                            XCTAssertEqual(hour % (has && three ? 3 : 24), 0, "\(who), widget \(i)"); XCTAssertGreaterThan(entry.date, start)
                        }
                    }
                    model.choices.everyThreeHours.toggle(); await model.scheduling?.value
                    XCTAssertEqual(planned?.reminderOn, saved.reminderOn, who); XCTAssertEqual(planned?.topic, must.topic, who); XCTAssertEqual(planned?.bible, bible, who)
                }
            }
        }
    }

    /// A tap on the verse is over when another verse or another Bible is picked, and not for any other reason.
    func testWhatEndsATapOnTheVerse() {
        let changes: [(String, Bool, (AppModel) -> Void)] = [
            ("a topic", true, { $0.pick(topic: .hope) }), ("the daily verse", true, { $0.pick(topic: nil) }), ("once a day", true, { $0.choices.everyThreeHours = false }),
            ("the other Bible", true, { $0.choices.bible = .worldEnglish }), ("a style", false, { $0.pick(style: .gold) }), ("the day", true, { $0.pick(.day) }), ("a kept verse", true, { $0.pick(.keep(VerseLibrary.shared.all[0])) }), ("the time", false, { $0.choices.reminderMinutes = 5 }),
        ]
        for (what, ends, change) in changes {
            let store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)
            var paid = Choices(); paid.topic = .peace; store.choices = paid; store.plus = .yearly
            let model = AppModel(store: store)
            model.swapBible(at: .now); XCTAssertNotNil(model.otherBibleUntil)
            change(model); XCTAssertEqual(model.otherBibleUntil == nil, ends, what); XCTAssertEqual(store.otherBibleUntil == nil, ends, what)
        }
    }

    /// What the app does with each answer of the iPhone, for someone who wants the reminder and someone who does not.
    func testEachAnswerAboutNotifications() async {
        let answers: [(UNAuthorizationStatus?, Bool, Bool, Bool)] = [(.authorized, true, false, false), (.denied, true, true, false), (.notDetermined, false, false, true), (nil, true, false, true)]
        for wants in [true, false] {
            for (answer, stays, refused, asks) in answers {
                let store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!), what = "\(wants), \(answer.map { "\($0.rawValue)" } ?? "none")"
                var paid = Choices(); paid.reminderOn = wants; store.choices = paid; store.plus = .monthly
                let model = AppModel(store: store)
                model.schedule = { _ in }; model.askPermission = { answer }
                await model.checkReminderPermission()
                XCTAssertEqual(model.choices.reminderOn, wants && stays, what); XCTAssertEqual(model.remindersRefused, wants && refused, what)
                XCTAssertEqual(model.reminderIsOn, wants && stays && !refused, what)
                let needs = await model.reminderNeedsPermission(); XCTAssertEqual(needs, asks, what)
            }
        }
    }

    /// For someone who never paid and for someone whose Plus ended. None of this may open the Plus page, and all of it is kept.
    func testFreeThingsStayFree() throws {
        for ended in [false, true] {
            let store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!), who = ended ? "Plus ended" : "never paid"
            if ended {
                var paid = Choices(); paid.topic = .peace; paid.style = .rose; paid.reminderOn = true
                store.choices = paid; store.plus = .yearly
            }
            let model = AppModel(store: store), now = Date.now
            model.set(plus: .none); model.showsEnded = false
            func check(_ what: String, _ kept: (ChoicesStore) -> Bool, line: UInt = #line) {
                XCTAssertFalse(model.showsPlus, "\(who): \(what) opened the Plus page", line: line); XCTAssertFalse(store.sawPlusPage, line: line)
                XCTAssertTrue(kept(store), "\(who): \(what) was not kept", line: line)
                model.showsPlus = false
            }
            for style in ArchStyle.allCases where style == .cobalt { model.pick(style: style); check("Cobalt") { $0.choices.style == .cobalt } }
            model.pick(topic: nil); check("Daily verse") { $0.choices.topic == nil }
            for bible in [Bible.worldEnglish, .kingJames] {
                model.choices.bible = bible; check(bible.rawValue) { $0.choices.bible == bible }
                XCTAssertEqual(model.content(at: now).bible, bible); XCTAssertEqual(VerseProvider(store: store).entries(plus: .none).map(\.content.bible), Array(repeating: bible, count: 4))
                for _ in 0..<3 {
                    model.swapBible(at: now); check("tap on the verse") { $0.otherBibleUntil != nil }
                    XCTAssertEqual(model.content(at: now).bible, bible.other)
                    XCTAssertEqual(VerseProvider(store: store).entries(plus: .none)[0].content.bible, bible.other, "The widget")
                    model.swapBible(at: now); check("second tap on the verse") { $0.otherBibleUntil == nil }
                }
            }
            let many = Array(VerseLibrary.shared.all.prefix(40))
            for verse in many { model.favorites.toggle(verse); check("heart") { $0.favorites.contains(verse) } }
            XCTAssertEqual(AppModel(store: store).savedVerses.count, 40)
            XCTAssertNotNil(VersePicture(model.content(at: now)), who); XCTAssertNotNil(VersePicture(model.content(of: many[0])), who)
            XCTAssertEqual(model.favorites.text(.kingJames, name: "King James").components(separatedBy: "\n\n").count, 40)
        }
    }

    /// Every new part of Plus: closed for someone free, open with Plus, and gone everywhere when it ends.
    func testEveryNewPartOfPlus() throws {
        let verse = VerseLibrary.shared.all[7], photo = try XCTUnwrap(OwnPhoto.save(Debug.photo))
        defer { OwnPhoto.clean(keeping: nil) }
        let morning = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: .now)!, night = Calendar.current.date(bySettingHour: 22, minute: 0, second: 0, of: .now)!
        let free = AppModel(store: ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)).content(at: morning)
        for want in [Want.day, .keep(verse), .learn(verse), .photo(photo), .icon(.rose), .nightReminder] {
            let store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!), model = AppModel(store: store), before = model.choices
            model.pick(want); XCTAssertTrue(model.showsPlus, "\(want)"); XCTAssertEqual(model.want, want); XCTAssertEqual(model.choices, before); XCTAssertEqual(model.content(at: morning), free)
            model.showsPlus = false; model.plusPageClosed(); model.set(plus: .monthly)
            model.pick(want); XCTAssertFalse(model.showsPlus, "\(want)"); XCTAssertNil(model.want)
            let shown = [morning, night].map { model.content(at: $0) }
            switch want {
            case .day: XCTAssertEqual(shown.map(\.style), [.gold, .night]); XCTAssertNotEqual(shown[0].verse, shown[1].verse)
            case .keep, .learn: XCTAssertEqual(shown.map(\.verse), [verse, verse])
            case .photo: XCTAssertEqual(shown.map(\.photo), [photo, photo])
            default: XCTAssertEqual(shown[0], free)
            }
            XCTAssertEqual(VerseProvider(store: store).entries(plus: .monthly)[0].content, model.content(at: .now), "The widget shows the same")
            model.set(plus: .none)
            XCTAssertEqual(model.content(at: morning), free, "\(want) stayed in the app"); XCTAssertNil(VerseProvider(store: store).entries(plus: .none)[0].content.photo)
        }
    }

    /// The preview is what the widget would really show, and trying changes nothing.
    func testThePreviewIsHonest() {
        let store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!), model = AppModel(store: store), now = Date.now, before = model.choices
        for want in [Want.topic(.grief), .style(.rose), .day, .keep(VerseLibrary.shared.all[9])] {
            let preview = model.preview(of: want, at: now)
            XCTAssertEqual(model.choices, before)
            let buyer = AppModel(store: ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!))
            buyer.set(plus: .monthly); buyer.pick(want)
            XCTAssertEqual(buyer.content(at: now), preview, "\(want)")
        }
        let learning = model.preview(of: .learn(VerseLibrary.shared.all[9]), at: now)
        XCTAssertEqual(learning.hiding, 3); XCTAssertTrue(learning.full.contains("_"))
    }

    func testLearningInTheAppAndOnTheWidget() async throws {
        let store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!), model = AppModel(store: store), verse = VerseLibrary.shared.all[5]
        model.set(plus: .yearly); model.pick(.learn(verse))
        XCTAssertEqual(model.content(at: .now).hiding, 0, "Every word on the first day")
        model.choices.learningSince = Calendar.current.date(byAdding: .day, value: -6, to: .now)
        XCTAssertEqual(model.content(at: .now).hiding, 6); XCTAssertTrue(model.content(at: .now).withAllWords.full == verse.text(.kingJames))
        XCTAssertEqual(model.content(of: verse).full, verse.text(.kingJames), "A picture that is sent has every word")
        model.tapVerse(at: .now)
        XCTAssertEqual(model.content(at: .now).hiding, 0); XCTAssertEqual(model.content(at: .now).bible, .kingJames)
        let entries = VerseProvider(store: store).entries(plus: .yearly)
        XCTAssertEqual(entries[0].content.hiding, 0); XCTAssertEqual(entries[1].content.hiding, 6, "A minute later they hide again")
        XCTAssertEqual(entries[1].date.timeIntervalSince(entries[0].date), 60, accuracy: 5)
        model.tapVerse(at: .now); XCTAssertEqual(model.content(at: .now).hiding, 6)
        model.stopKeeping(); XCTAssertNotEqual(model.choices.keptVerse, verse.id); XCTAssertEqual(model.content(at: .now).hiding, 0)
    }

    /// The copies are small enough for a widget, lose the hidden details and are deleted when they are not used.
    func testOwnPhoto() throws {
        func files() -> Int { ((try? FileManager.default.contentsOfDirectory(atPath: OwnPhoto.folder.path)) ?? []).count }
        OwnPhoto.clean(keeping: nil); XCTAssertEqual(files(), 0)
        let store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!), model = AppModel(store: store)
        XCTAssertFalse(model.pick(photo: Data("no picture".utf8))); XCTAssertFalse(model.showsPlus)
        XCTAssertTrue(model.pick(photo: Debug.photo)); XCTAssertTrue(model.showsPlus); XCTAssertEqual(files(), 2)
        model.showsPlus = false; model.plusPageClosed(); XCTAssertEqual(files(), 0, "Only tried on")
        model.set(plus: .monthly); XCTAssertTrue(model.pick(photo: Debug.photo)); let first = model.choices.photo
        XCTAssertTrue(model.pick(photo: Debug.photo)); XCTAssertNotEqual(model.choices.photo, first); XCTAssertEqual(files(), 2)
        let small = try XCTUnwrap(OwnPhoto.image(model.choices.photo, .widget))
        XCTAssertEqual(max(small.size.width, small.size.height) * small.scale, 800, accuracy: 1)
        model.set(plus: .none); XCTAssertNil(model.content(at: .now).photo); XCTAssertEqual(files(), 2, "Kept for when they come back")
        model.removePhoto(); XCTAssertEqual(files(), 0); XCTAssertNil(store.choices.photo)
    }

    func testEveryStyleHasItsIcon() {
        for style in ArchStyle.allCases {
            XCTAssertNotNil(UIImage(named: "icon-\(style.rawValue)"), style.rawValue)
            let icons = (Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any])?["CFBundleAlternateIcons"] as? [String: Any]
            if let name = AppIcon.name(style) { XCTAssertNotNil(icons?[name], "\(name) is not in the app") }
        }
    }

    func testTheWholeBibleIsInTheApp() async {
        for bible in Bible.allCases {
            for book in Book.all { XCTAssertEqual(Scripture.app.chapter(Passage(book: book.id, chapter: book.chapters), bible).isEmpty, false, "\(book.name) \(bible)") }
            let start = Date.now, found = await Scripture.find("still waters", bible)
            XCTAssertEqual(found.lines.map(\.place.title), ["Psalm 23:2"]); print("MEMORY| search took \(Date.now.timeIntervalSince(start)) seconds")
        }
    }

    func testPlannedRemindersKeepTheMinute() {
        var choices = Choices()
        choices.reminderOn = true; choices.reminderMinutes = 8 * 60 + 45
        let planned = Reminders.requests(choices)
        XCTAssertEqual(planned.count, 60); XCTAssertEqual(Set(planned.map(\.identifier)).count, 60)
        for request in planned {
            let time = (request.trigger as? UNCalendarNotificationTrigger)?.dateComponents
            XCTAssertEqual(time?.hour, 8); XCTAssertEqual(time?.minute, 45); XCTAssertFalse(request.content.body.isEmpty)
        }
    }

    func testTapOnTheVerseShowsTheOtherBible() async {
        let store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!), model = AppModel(store: store)
        let now = Date.now
        model.swapBible(at: now); XCTAssertEqual(model.content(at: now).bible, .worldEnglish)
        XCTAssertEqual(AppModel(store: store).content(at: now).bible, .worldEnglish, "Still there after closing the app")
        await model.scheduling?.value
        var plans = 0
        model.schedule = { _ in plans += 1 }
        store.swapBible(at: now); await model.becameActive()
        await model.scheduling?.value; XCTAssertEqual(plans, 1, "Each visit fills the next 60 days again")
        XCTAssertEqual(model.content(at: now).bible, .kingJames, "A tap on a widget reaches the app")
        model.swapBible(at: now); model.choices.bible = .worldEnglish
        XCTAssertEqual(model.content(at: now).bible, .worldEnglish, "Choosing a Bible ends the tap")
    }

    func testFavoritesAreFreeAndStayWhenPlusEnds() {
        let store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!), model = AppModel(store: store)
        let verse = model.content(at: .now).verse
        model.favorites.toggle(verse); XCTAssertFalse(model.showsPlus)
        model.set(plus: .monthly); model.set(plus: .none)
        XCTAssertEqual(AppModel(store: store).savedVerses, [verse])
    }

    func testRatingRequestOnlyAfterFinishingSomething() {
        let store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!), model = AppModel(store: store)
        let later = Date.now.addingTimeInterval(4 * 86400)
        model.finishedWelcome(); model.didFinishSomething()
        XCTAssertFalse(model.shouldAskForRating(), "Not on the first day")
        XCTAssertFalse(model.shouldAskForRating(now: later), "Nothing was finished since")
        model.startNewVisit(); model.pick(topic: .hope); model.showsPlus = false; model.didFinishSomething()
        XCTAssertFalse(model.shouldAskForRating(now: later), "Not in the same visit as the Plus page")
        model.startNewVisit(); model.didFinishSomething()
        XCTAssertTrue(model.shouldAskForRating(now: later))
        model.startNewVisit(); model.didFinishSomething()
        XCTAssertFalse(model.shouldAskForRating(now: later.addingTimeInterval(86400)), "Not again the next day")
    }

    func testPlusPageStaysAwayAfterTheRatingRequest() async {
        let store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!), model = AppModel(store: store)
        model.widgetIsAdded = { true }
        store.firstDay = .now.addingTimeInterval(-4 * 86400)
        model.didFinishSomething()
        XCTAssertTrue(model.shouldAskForRating())
        let shown = await model.shouldShowPlusOnce(); XCTAssertFalse(shown)
    }
}

/// Reads back the reminders that the iPhone itself is holding. Tools/test.sh runs this last on each phone,
/// because it lets the app send reminders without asking, and the screen tests need the question.
@MainActor
final class WaitingReminderTests: XCTestCase {
    private let center = UNUserNotificationCenter.current()

    override func setUp() async throws {
        // The app behind the tests plans its own reminders when it opens. That has to be over first.
        try await Task.sleep(for: .seconds(4))
        _ = try await center.requestAuthorization(options: [.provisional, .alert, .sound])
    }

    override func tearDown() async throws { center.removeAllPendingNotificationRequests() }

    /// What must be waiting: one line for each day, with its date, time and verse.
    private func lines(_ choices: Choices) -> [String] { Reminders.requests(choices).map { line($0) }.sorted() }

    private func line(_ r: UNNotificationRequest) -> String {
        let d = (r.trigger as? UNCalendarNotificationTrigger)?.dateComponents
        return "\(d?.year ?? 0)-\(d?.month ?? 0)-\(d?.day ?? 0) \(d?.hour ?? 0):\(d?.minute ?? 0) \(r.content.title) \(r.content.body)"
    }

    /// The iPhone needs a moment to put a list away.
    private func expect(_ want: [String], _ what: String, _ model: AppModel, line: UInt = #line) async throws {
        await model.scheduling?.value
        var got: [String] = []
        for _ in 0..<40 {
            got = await center.pendingNotificationRequests().map { self.line($0) }.sorted()
            if got == want { return }
            try await Task.sleep(for: .milliseconds(250))
        }
        // Tells a fault of the app from an iPhone that takes no reminders at all. The iOS 27.2 simulator says it is allowed
        // to send them and then refuses every one: "Source is not authorized" (seen Dec 27, 2026).
        let permission = await center.notificationSettings().authorizationStatus.rawValue
        var answer = "taken"
        do {
            let content = UNMutableNotificationContent(); content.title = "Test"
            try await center.add(UNNotificationRequest(identifier: "test", content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 86400, repeats: false)))
        } catch { answer = "\(error)" }
        try await Task.sleep(for: .seconds(2))
        let held = await center.pendingNotificationRequests().count
        print("AUDIT| permission \(permission), one plain reminder: \(answer), then the iPhone holds \(held)")
        center.removePendingNotificationRequests(withIdentifiers: ["test"])
        if #available(iOS 27, *), answer.contains("Source is not authorized"), permission != UNAuthorizationStatus.denied.rawValue {
            throw XCTSkip("This simulator takes no reminders at all, so this is NOT tested here.")
        }
        XCTFail("\(what): the iPhone holds \(got.count) reminders, not the \(want.count) it should. First: \(got.first ?? "none")", line: line)
    }

    /// Someone who only ever wanted the one at night, on an iPhone where the app never sent anything.
    func testTheNightReminderComesAlone() async throws {
        UserDefaults.standard.removeObject(forKey: "remindersEverOn")
        let model = AppModel(store: ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!))
        model.set(plus: .monthly)
        var c = model.choices
        c.nightReminderOn = true; model.choices = c
        XCTAssertEqual(lines(c).count, 60); XCTAssertFalse(c.reminderOn)
        try await expect(lines(c), "Only at night", model)
    }

    func testTheIPhoneHoldsOnlyWhatIsInForce() async throws {
        let store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!), model = AppModel(store: store)
        model.set(plus: .yearly)
        var c = model.choices
        c.topic = .peace; c.reminderOn = true; c.reminderMinutes = 8 * 60 + 45
        model.choices = c
        XCTAssertEqual(lines(c).count, 60)
        try await expect(lines(c), "Peace at 8:45", model)

        c.topic = .hope; model.choices = c; try await expect(lines(c), "After another topic", model)
        c.reminderMinutes = 21 * 60; model.choices = c; try await expect(lines(c), "After another time", model)
        c.bible = .worldEnglish; model.choices = c; try await expect(lines(c), "After another Bible", model)
        c.reminderOn = false; model.choices = c; try await expect([], "After switching reminders off", model)
        c.reminderOn = true; model.choices = c; try await expect(lines(c), "After switching them on again", model)

        c.nightReminderOn = true; model.choices = c; XCTAssertEqual(Set(lines(c)).count, 60); try await expect(lines(c), "Two a day", model)

        model.set(plus: .none); try await expect(lines(c.inForce(.none)), "After Plus ended", model)
        XCTAssertTrue(model.choices.reminderOn, "Saved for when they come back")
        model.set(plus: .monthly); try await expect(lines(c), "After coming back", model)

        // Plus ends right after a change, while the reminders for that change are still being handed over.
        c.topic = .love; model.choices = c; model.set(plus: .none)
        try await expect(lines(c.inForce(.none)), "Ended in the middle of planning", model)
    }

    /// The plan ran out while the app was closed, so the iPhone still holds paid reminders when the app opens.
    func testOpeningTheAppAfterPlusEndedMakesThemFree() async throws {
        let store = ChoicesStore(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!), model = AppModel(store: store)
        model.set(plus: .yearly)
        var c = model.choices
        c.topic = .peace; c.reminderOn = true
        model.choices = c
        try await expect(lines(c), "With Plus", model)
        let opened = AppModel(store: store)
        XCTAssertEqual(opened.plus, .yearly, "The old answer")
        await opened.becameActive()
        XCTAssertEqual(opened.plus, .none)
        try await expect(lines(c.inForce(.none)), "After opening the app", opened)
    }
}

/// Memory must level off, however many verses are drawn.
@MainActor
final class MemoryTests: XCTestCase {
    private func megabytes() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let ok = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return ok == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }

    func testDrawingManyPicturesLevelsOff() {
        func draw(_ verses: ArraySlice<Verse>) {
            for verse in verses { autoreleasepool { _ = VersePicture(VerseContent(verse: verse, bible: .kingJames, style: .rose)) } }
        }
        let all = VerseLibrary.shared.all
        draw(all[0..<40])
        let before = megabytes()
        draw(all[40..<240])
        let after = megabytes()
        print("MEMORY| \(before) MB, then \(after) MB")
        XCTAssertLessThan(after - before, 40)
    }
}

/// Checks every verse, in both Bibles, against the curve of the arch.
@MainActor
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

/// Draws the widgets at their real sizes so they can be looked at.
@MainActor
final class PictureTests: XCTestCase {
    /// The first App Store picture: one verse in both Bibles.
    func testStoreWidgets() throws {
        let verse = try XCTUnwrap(VerseLibrary.shared.all.first { $0.id == "1CO 16:14" })
        for (name, bible) in [("widget-kjv", Bible.kingJames), ("widget-web", .worldEnglish)] {
            keep(name, MediumVerse(content: VerseContent(verse: verse, bible: bible, style: .cobalt), tappable: true)
                .frame(width: 338, height: 158).clipShape(.rect(cornerRadius: 24)), scale: 3)
        }
        // One day with the topics the app starts with, and Psalm 23 while it is learned.
        var day = Choices(); day.followsDay = true
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 3, day: 12))!
        for part in DayPart.allCases {
            let time = Calendar.current.date(bySettingHour: part.hour, minute: 5, second: 0, of: date)!
            keep("widget-day-\(part.rawValue)", MediumVerse(content: VerseContent(at: time, choices: day, otherUntil: nil, wordsUntil: nil), tappable: true)
                .frame(width: 338, height: 158).clipShape(.rect(cornerRadius: 24)), scale: 3)
        }
        let psalm = try XCTUnwrap(VerseLibrary.shared.all.first { $0.id == "PSA 23:1" })
        for step in [1, 3, 6] {
            keep("widget-learn-\(step)", MediumVerse(content: VerseContent(verse: psalm, bible: .kingJames, style: .cobalt, hiding: step, isLearning: true), tappable: true)
                .frame(width: 338, height: 158).clipShape(.rect(cornerRadius: 24)), scale: 3)
        }
    }

    private func keep(_ name: String, _ view: some View, scale: CGFloat = 2) {
        let r = ImageRenderer(content: view)
        r.scale = scale
        guard let image = r.uiImage else { return XCTFail(name) }
        let a = XCTAttachment(image: image)
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }

    /// In the Clear and Tinted looks the iPhone paints everything one color, so a painted background would
    /// turn into a blank square.
    func testClearAndTintedWidgetsPaintNoBackground() throws {
        let c = VerseContent(verse: VerseLibrary.shared.all[0], bible: .kingJames, style: .coral)
        let views: [(String, AnyView)] = [
            ("small", AnyView(DoorVerse(content: c, large: false, fullColor: false).frame(width: 158, height: 158))),
            ("medium", AnyView(MediumVerse(content: c, fullColor: false).frame(width: 338, height: 158))),
            ("large", AnyView(DoorVerse(content: c, large: true, fullColor: false).frame(width: 338, height: 354))),
        ]
        for (name, view) in views {
            let image = try XCTUnwrap(ImageRenderer(content: view).cgImage)
            var alpha = [UInt8](repeating: 0, count: image.width * image.height)
            let ctx = try XCTUnwrap(CGContext(data: &alpha, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width,
                                              space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue))
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            let painted = Double(alpha.filter { $0 > 20 }.count) / Double(alpha.count)
            XCTAssertGreaterThan(painted, 0.01, "\(name) shows no words")
            XCTAssertLessThan(painted, 0.4, "\(name) paints a background")
        }
    }

    /// The new widgets and the wallpaper, to look at.
    func testNewPictures() throws {
        let photo = try XCTUnwrap(OwnPhoto.save(Debug.photo)), verse = VerseLibrary.shared.verse(at: .now, choices: Choices())
        defer { OwnPhoto.clean(keeping: nil) }
        func widgets(_ c: VerseContent) -> some View {
            HStack(alignment: .top, spacing: 14) {
                DoorVerse(content: c, large: false, tappable: true).frame(width: 158, height: 158).clipShape(.rect(cornerRadius: 24))
                MediumVerse(content: c, tappable: true).frame(width: 338, height: 158).clipShape(.rect(cornerRadius: 24))
                DoorVerse(content: c, large: true, tappable: true).frame(width: 338, height: 354).clipShape(.rect(cornerRadius: 24))
                LockVerse(content: c).foregroundStyle(.white).frame(width: 160, height: 72).padding(8).background(.black)
            }
        }
        var day = Choices(); day.followsDay = true
        keep("widgets-day", VStack(spacing: 14) {
            ForEach(DayPart.allCases) { part in
                widgets(VerseContent(at: Calendar.current.date(bySettingHour: part.hour, minute: 5, second: 0, of: .now)!, choices: day, otherUntil: nil, wordsUntil: nil))
            }
        })
        keep("widgets-photo", VStack(spacing: 14) { ForEach([ArchStyle.cobalt, .gold, .rose]) { widgets(VerseContent(verse: verse, bible: .worldEnglish, style: $0, photo: photo)) } })
        keep("widgets-learning", VStack(spacing: 14) { ForEach([1, 3, 6], id: \.self) { widgets(VerseContent(verse: verse, bible: .kingJames, style: .olive, hiding: $0, isLearning: true)) } })
        let longest = VerseLibrary.shared.all.max { $0.text(.kingJames).count < $1.text(.kingJames).count }!
        keep("wallpapers", HStack(spacing: 14) {
            WallpaperCard(content: VerseContent(verse: verse, bible: .kingJames, style: .cobalt), size: CGSize(width: 402, height: 874))
            WallpaperCard(content: VerseContent(verse: longest, bible: .kingJames, style: .coral), size: CGSize(width: 402, height: 874))
            WallpaperCard(content: VerseContent(verse: verse, bible: .kingJames, style: .night, photo: photo), size: CGSize(width: 402, height: 874))
            WallpaperCard(content: VerseContent(verse: longest, bible: .kingJames, style: .rose), size: CGSize(width: 375, height: 667))
            WallpaperCard(content: VerseContent(verse: verse, bible: .kingJames, style: .gold), size: CGSize(width: 820, height: 1180))
        }, scale: 1)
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
                    DoorVerse(content: c, large: false, tappable: true).frame(width: 158, height: 158).clipShape(.rect(cornerRadius: 24))
                    MediumVerse(content: c, tappable: true).frame(width: 338, height: 158).clipShape(.rect(cornerRadius: 24))
                    MediumVerse(content: c, fullColor: false, tappable: true).frame(width: 338, height: 158).background(.gray).clipShape(.rect(cornerRadius: 24))
                    LockVerse(content: c).foregroundStyle(.white).frame(width: 160, height: 72).padding(8).background(.black)
                }
            }
        }.padding(20).background(Color(white: 0.9)))
        keep("widgets-large", HStack(spacing: 14) {
            ForEach(picks.prefix(4), id: \.1) { verse, style in
                DoorVerse(content: VerseContent(verse: verse, bible: .kingJames, style: style), large: true, tappable: true).frame(width: 338, height: 354).clipShape(.rect(cornerRadius: 24))
            }
        }.padding(20))
        keep("share", HStack(spacing: 14) {
            ForEach(picks.prefix(4), id: \.1) { verse, style in ShareCard(content: VerseContent(verse: verse, bible: .worldEnglish, style: style)) }
        })
        XCTAssertNotNil(VersePicture(VerseContent(verse: usual, bible: .kingJames, style: .cobalt)))
    }
}

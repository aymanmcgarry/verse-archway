import ArchwayCore
import Foundation
import StoreKit

enum AppGroup {
    static let id = "group.app.versearchway"
    static var store: ChoicesStore { ChoicesStore(defaults: UserDefaults(suiteName: id) ?? .standard) }
}

enum PlusProduct {
    static let monthly = "app.versearchway.plus.monthly"
    static let yearly = "app.versearchway.plus.yearly"
    static let all = [monthly, yearly]

    /// Asks the iPhone what has been bought. Works with no internet.
    static func currentState() async -> PlusState { await current().state }

    /// The same, with the moment until which it is paid and whether it will renew then.
    static func current() async -> (state: PlusState, end: Date?, renews: Bool) {
        var found: (state: PlusState, end: Date?, renews: Bool) = (.none, nil, false)
        for await result in Transaction.currentEntitlements {
            guard case .verified(let t) = result, t.revocationDate == nil else { continue }
            // iOS 27 still lists a purchase that a parent refused, and a plan whose renewal could not be paid.
            // The first has state 0, which no real plan has. Days of grace have a state of their own and stay open.
            let status = await t.subscriptionStatus, planState = status?.state
            var renews = false
            if case .verified(let renewal)? = status?.renewalInfo { renews = renewal.willAutoRenew }
            if planState?.rawValue == 0 || planState == .inBillingRetryPeriod { continue }
            if t.productID == yearly { return (.yearly, t.expirationDate, renews) }
            if t.productID == monthly { found = (.monthly, t.expirationDate, renews) }
        }
        return found
    }

    /// True while Apple keeps trying a card that was refused.
    static func paymentFailed() async -> Bool {
        for id in all {
            guard case .verified(let t)? = await Transaction.latest(for: id) else { continue }
            if await t.subscriptionStatus?.state == .inBillingRetryPeriod { return true }
        }
        return false
    }
}

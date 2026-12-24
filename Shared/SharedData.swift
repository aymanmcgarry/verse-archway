import ArchwayCore
import Foundation
import StoreKit

enum AppGroup {
    static let id = "group.app.versearchway"
    static var store: ChoicesStore { ChoicesStore(defaults: UserDefaults(suiteName: id) ?? .standard) }
}

enum PlusProduct {
    static let yearly = "app.versearchway.plus.yearly"
    static let once = "app.versearchway.plus.once"
    static let all = [yearly, once]

    /// Asks the iPhone what has been bought. Works with no internet.
    static func currentState() async -> PlusState {
        var state = PlusState.none
        for await result in Transaction.currentEntitlements {
            guard case .verified(let t) = result, t.revocationDate == nil else { continue }
            if t.productID == once { return .lifetime }
            if t.productID == yearly { state = .yearly }
        }
        return state
    }
}

import Observation
import StoreKit
import SwiftUI

@MainActor @Observable
final class Shop {
    enum Outcome { case bought, cancelled, waiting, failed }

    private(set) var monthly: Product?
    private(set) var yearly: Product?
    private(set) var isLoading = false

    var isReady: Bool { monthly != nil && yearly != nil }

    func load() async {
        guard !isReady, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        guard let products = try? await Product.products(for: PlusProduct.all) else { return }
        monthly = products.first { $0.id == PlusProduct.monthly }
        yearly = products.first { $0.id == PlusProduct.yearly }
    }

    /// The page passes SwiftUI's own purchase action, so Apple's payment sheet opens in front of it.
    func buy(_ product: Product, with action: PurchaseAction?, secondTry: Bool = false) async -> Outcome {
        do {
            let result = if let action { try await action(product) } else { try await product.purchase() }
            switch result {
            case .success(.verified(let t)):
                await t.finish()
                // iOS 27 can answer with the old plan that has ended, and sell nothing. Asking once more then sells the new one.
                if let end = t.expirationDate, end < .now { return secondTry ? .failed : await buy(product, with: action, secondTry: true) }
                return .bought
            case .success(.unverified): return .failed
            case .userCancelled: return .cancelled
            case .pending: return .waiting
            @unknown default: return .failed
            }
        } catch StoreKitError.userCancelled {
            return .cancelled
        } catch {
            return .failed
        }
    }
}

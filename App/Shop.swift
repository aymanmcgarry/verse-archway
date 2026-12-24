import Observation
import StoreKit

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

    func buy(_ product: Product) async -> Outcome {
        do {
            switch try await product.purchase() {
            case .success(.verified(let t)):
                await t.finish()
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

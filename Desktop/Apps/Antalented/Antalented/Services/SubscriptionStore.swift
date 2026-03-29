import Foundation
import StoreKit

@MainActor
final class SubscriptionStore: ObservableObject {
    enum Plan: String, CaseIterable, Identifiable {
        case monthly
        case annual

        var id: String { rawValue }

        var productID: String {
            switch self {
            case .monthly: return "ArchetypeMonthly"
            case .annual: return "ArchetypeYearly"
            }
        }

        var title: String {
            switch self {
            case .monthly: return "Monthly Access"
            case .annual: return "Annual Access"
            }
        }

        var fallbackPrice: String {
            switch self {
            case .monthly: return "$9.99"
            case .annual: return "$39.99"
            }
        }

        var billingSuffix: String {
            switch self {
            case .monthly: return "/ month"
            case .annual: return "/ year"
            }
        }

        var badge: String {
            switch self {
            case .monthly: return "MOST FLEXIBLE"
            case .annual: return "BEST VALUE"
            }
        }
    }

    enum AccessState: Equatable {
        case checking
        case inactive
        case active(Plan)
    }

    @Published private(set) var accessState: AccessState = .checking
    @Published private(set) var availableProducts: [String: Product] = [:]
    @Published private(set) var isLoadingProducts = false
    @Published private(set) var isPurchasing = false
    @Published private(set) var isRestoring = false
    @Published private(set) var isEligibleForAnnualTrial: Bool?
    @Published var purchaseErrorMessage: String?
    @Published private(set) var isUsingDebugAccess = false

    var hasPremiumAccess: Bool {
        if case .active = accessState { return true }
        return false
    }

    private var updatesTask: Task<Void, Never>?

    init() {
        updatesTask = Task { await observeTransactionUpdates() }
        Task { await prepare() }
    }

    deinit {
        updatesTask?.cancel()
    }

    func prepare() async {
        await loadProductsIfNeeded()
        await refreshEntitlements()
    }

    func refreshStore() async {
        await loadProducts(forceReload: true)
        await refreshEntitlements()
    }

    func purchase(plan: Plan) async -> Bool {
        purchaseErrorMessage = nil
        await loadProductsIfNeeded()
        guard let product = availableProducts[plan.productID] else {
            purchaseErrorMessage = "The \(plan.title.lowercased()) plan is not available yet."
            return false
        }

        isPurchasing = true
        defer { isPurchasing = false }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await transaction.finish()
                await refreshEntitlements()
                return hasPremiumAccess
            case .pending:
                purchaseErrorMessage = "Purchase is pending approval."
                return false
            case .userCancelled:
                return false
            @unknown default:
                purchaseErrorMessage = "Purchase could not be completed."
                return false
            }
        } catch {
            purchaseErrorMessage = error.localizedDescription
            return false
        }
    }

    func restorePurchases() async -> Bool {
        purchaseErrorMessage = nil
        isRestoring = true
        defer { isRestoring = false }

        do {
            try await AppStore.sync()
            await refreshEntitlements()
            if !hasPremiumAccess {
                purchaseErrorMessage = "No active subscription was found to restore."
            }
            return hasPremiumAccess
        } catch {
            purchaseErrorMessage = error.localizedDescription
            return false
        }
    }

    func product(for plan: Plan) -> Product? {
        availableProducts[plan.productID]
    }

    func headline(for plan: Plan) -> String {
        "\(priceText(for: plan)) \(plan.billingSuffix)"
    }

    func priceText(for plan: Plan) -> String {
        product(for: plan)?.displayPrice ?? plan.fallbackPrice
    }

    func trialText(for plan: Plan) -> String? {
        guard plan == .annual else { return nil }
        if isEligibleForAnnualTrial != false { return "7-day free trial" }
        return nil
    }

    func detailText(for plan: Plan) -> String {
        switch plan {
        case .monthly:
            return "Renews monthly. Cancel anytime."
        case .annual:
            if let trialText = trialText(for: .annual) {
                return "\(trialText), then \(priceText(for: .annual)) / year."
            }
            return "One year of full access. Cancel anytime."
        }
    }

    func savingsText(for plan: Plan) -> String? {
        plan == .annual ? "Save 67% vs monthly" : nil
    }

    func ctaTitle(for plan: Plan) -> String {
        switch plan {
        case .monthly:
            return "Continue for \(headline(for: .monthly))"
        case .annual:
            return trialText(for: .annual) != nil ? "Start 7-Day Free Trial" : "Continue for \(headline(for: .annual))"
        }
    }

    private func loadProductsIfNeeded() async {
        guard availableProducts.isEmpty else { return }
        await loadProducts(forceReload: false)
    }

    private func loadProducts(forceReload: Bool) async {
        guard !isLoadingProducts else { return }
        if !forceReload, !availableProducts.isEmpty { return }

        isLoadingProducts = true
        defer { isLoadingProducts = false }

        do {
            let products = try await Product.products(for: Plan.allCases.map(\.productID))
            availableProducts = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
            isEligibleForAnnualTrial = products.contains { $0.id == Plan.annual.productID && $0.subscription?.introductoryOffer != nil }
        } catch {
            purchaseErrorMessage = error.localizedDescription
        }
    }

    private func refreshEntitlements() async {
        var activePlan: Plan?

        for await result in Transaction.currentEntitlements {
            guard let transaction = try? checkVerified(result) else { continue }
            if let plan = Plan.allCases.first(where: { $0.productID == transaction.productID }) {
                activePlan = plan
            }
        }

        if let activePlan {
            accessState = .active(activePlan)
        } else {
            accessState = .inactive
        }
    }

    private func observeTransactionUpdates() async {
        for await update in Transaction.updates {
            _ = try? checkVerified(update)
            await refreshEntitlements()
        }
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .verified(let safe):
            return safe
        case .unverified:
            throw StoreError.failedVerification
        }
    }

    enum StoreError: Error {
        case failedVerification
    }
}

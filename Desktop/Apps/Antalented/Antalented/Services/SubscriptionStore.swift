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
            case .monthly:
                return "ArchetypeMonthly"
            case .annual:
                return "ArchetypeYearly"
            }
        }

        var title: String {
            switch self {
            case .monthly:
                return "Monthly Access"
            case .annual:
                return "Annual Access"
            }
        }

        var fallbackPrice: String {
            switch self {
            case .monthly:
                return "$9.99"
            case .annual:
                return "$39.99"
            }
        }

        var billingSuffix: String {
            switch self {
            case .monthly:
                return "/ month"
            case .annual:
                return "/ year"
            }
        }

        var badge: String {
            switch self {
            case .monthly:
                return "MOST FLEXIBLE"
            case .annual:
                return "BEST VALUE"
            }
        }

        var rank: Int {
            switch self {
            case .monthly:
                return 1
            case .annual:
                return 2
            }
        }

        init?(productID: String) {
            guard let matchedPlan = Self.allCases.first(where: { $0.productID == productID }) else {
                return nil
            }
            self = matchedPlan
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
        if case .active = accessState {
            return true
        }
        return false
    }

    private var updatesTask: Task<Void, Never>?
    private let debugAccessPlanKey = "antalented.debug.subscription.plan"

    init() {
        updatesTask = Task { await observeTransactionUpdates() }

        Task {
            await prepare()
        }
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
            if supportsDebugFallback {
                return activateDebugAccess(plan: plan)
            } else {
            purchaseErrorMessage = "The \(plan.title.lowercased()) plan is not available yet."
            return false
            }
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
                if supportsDebugFallback, let debugPlan = storedDebugPlan() {
                    return activateDebugAccess(plan: debugPlan)
                }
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

        if let offer = product(for: .annual)?.subscription?.introductoryOffer,
           offer.paymentMode == .freeTrial {
            return "\(offer.period.value)-\(offer.period.unit.shortLabel) free trial"
        }

        if isEligibleForAnnualTrial != false {
            return "7-day free trial"
        }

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
        guard plan == .annual else { return nil }
        return "Save 67% vs monthly"
    }

    func ctaTitle(for plan: Plan) -> String {
        switch plan {
        case .monthly:
            return "Continue for \(headline(for: .monthly))"
        case .annual:
            if trialText(for: .annual) != nil {
                return "Start 7-Day Free Trial"
            }
            return "Continue for \(headline(for: .annual))"
        }
    }

    private func loadProductsIfNeeded() async {
        guard availableProducts.isEmpty else {
            await refreshTrialEligibility()
            return
        }

        await loadProducts(forceReload: false)
    }

    private func loadProducts(forceReload: Bool) async {
        guard !isLoadingProducts else { return }
        if !forceReload, !availableProducts.isEmpty {
            await refreshTrialEligibility()
            return
        }

        isLoadingProducts = true
        defer { isLoadingProducts = false }

        do {
            let products = try await Product.products(for: Plan.allCases.map(\.productID))
            availableProducts = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
            await refreshTrialEligibility()
        } catch {
            if supportsDebugFallback {
            purchaseErrorMessage = nil
            } else {
            purchaseErrorMessage = error.localizedDescription
            }
        }
    }

    private func refreshTrialEligibility() async {
        guard let annualProduct = availableProducts[Plan.annual.productID],
              let groupID = annualProduct.subscription?.subscriptionGroupID else {
            isEligibleForAnnualTrial = nil
            return
        }

        isEligibleForAnnualTrial = await Product.SubscriptionInfo.isEligibleForIntroOffer(for: groupID)
    }

    private func refreshEntitlements() async {
        var activePlans: [Plan] = []

        for await result in Transaction.currentEntitlements {
            guard let transaction = verifiedTransaction(from: result) else { continue }
            guard let plan = Plan(productID: transaction.productID) else { continue }
            activePlans.append(plan)
        }

        if let bestPlan = activePlans.max(by: { $0.rank < $1.rank }) {
            clearDebugAccess()
            accessState = .active(bestPlan)
            isUsingDebugAccess = false
        } else if supportsDebugFallback, let debugPlan = storedDebugPlan() {
            accessState = .active(debugPlan)
            isUsingDebugAccess = true
        } else {
            accessState = .inactive
            isUsingDebugAccess = false
        }
    }

    private func observeTransactionUpdates() async {
        for await result in Transaction.updates {
            do {
                let transaction = try checkVerified(result)
                await transaction.finish()
                await refreshEntitlements()
            } catch {
                await MainActor.run {
                    self.purchaseErrorMessage = error.localizedDescription
                }
            }
        }
    }

    private func verifiedTransaction(
        from result: VerificationResult<Transaction>
    ) -> Transaction? {
        guard case .verified(let transaction) = result else { return nil }
        guard transaction.revocationDate == nil else { return nil }
        if let expirationDate = transaction.expirationDate, expirationDate < Date() {
            return nil
        }
        guard !transaction.isUpgraded else { return nil }
        return transaction
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .verified(let safeValue):
            return safeValue
        case .unverified:
            throw StoreError.failedVerification
        }
    }

    private var supportsDebugFallback: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    @discardableResult
    private func activateDebugAccess(plan: Plan) -> Bool {
        guard supportsDebugFallback else { return false }
        UserDefaults.standard.set(plan.rawValue, forKey: debugAccessPlanKey)
        isUsingDebugAccess = true
        accessState = .active(plan)
        purchaseErrorMessage = nil
        return true
    }

    private func storedDebugPlan() -> Plan? {
        guard supportsDebugFallback else { return nil }
        guard let rawValue = UserDefaults.standard.string(forKey: debugAccessPlanKey) else {
            return nil
        }
        return Plan(rawValue: rawValue)
    }

    private func clearDebugAccess() {
        if supportsDebugFallback {
            UserDefaults.standard.removeObject(forKey: debugAccessPlanKey)
        }
        isUsingDebugAccess = false
    }
}

private enum StoreError: LocalizedError {
    case failedVerification

    var errorDescription: String? {
        switch self {
        case .failedVerification:
            return "StoreKit could not verify the purchase."
        }
    }
}

private extension Product.SubscriptionPeriod.Unit {
    var shortLabel: String {
        switch self {
        case .day:
            return "day"
        case .week:
            return "week"
        case .month:
            return "month"
        case .year:
            return "year"
        @unknown default:
            return "day"
        }
    }
}

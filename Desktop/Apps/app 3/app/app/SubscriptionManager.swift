//  SubscriptionManager.swift
//  Handles StoreKit 2 subscription logic with a 3-day free-trial offer.

import StoreKit
import Combine

@MainActor
final class SubscriptionManager: ObservableObject {
    static let shared = SubscriptionManager()
    @Published private(set) var isSubscriber = false
    @Published var products: [Product] = [] // Optional: if you want to load products once
    
    private var updatesTask: Task<Void, Never>?
    
    private init() {
        // Listen for any transaction status changes
        updatesTask = Task {
            for await update in Transaction.updates {
                await handle(update)
            }
        }
        Task { await refreshStatus() }
        // Task { await loadProducts() } // Optional: load initial products
    }
    
    // Optional: If you want to fetch and store products centrally
    // func loadProducts(for ids: [String] = ["99"]) async {
    //     do {
    //         let storeProducts = try await Product.products(for: ids)
    //         self.products = storeProducts
    //     } catch {
    //         print("Failed to load products: \(error)")
    //         self.products = []
    //     }
    // }
    
    /// Purchases the product.
    func purchaseProduct(_ product: Product) async throws -> Transaction? {
        let result = try await product.purchase()
        
        switch result {
        case .success(let verification):
            if case .verified(let transaction) = verification {
                await transaction.finish()
                await refreshStatus() // Refresh status after purchase
                return transaction
            } else {
                throw PurchaseError.verificationFailed
            }
        case .userCancelled:
            throw PurchaseError.userCancelled
        case .pending:
            throw PurchaseError.pending
        @unknown default:
            throw PurchaseError.unknown
        }
    }
    
    // MARK: – Helpers
    
    // Renamed for clarity, can be called from PaywallView
    func refreshStatusAfterPurchase() async {
        await refreshStatus()
    }
    
    private func refreshStatus() async {
        let newStatus = await hasActiveEntitlement()
        let previousStatus = isSubscriber
        isSubscriber = newStatus
        
        // Sync to Supabase if status changed
        if previousStatus != newStatus {
            Task {
                await UserTrackingService.shared.updateSubscriptionStatus(newStatus)
            }
        }
    }
    
    private func handle(_ verification: VerificationResult<Transaction>) async {
        if case .verified(_) = verification {
            // If it's a new purchase, it might need finishing by the purchase flow.
            // If it's a renewal or other update, this handle takes care of it.
            // await transaction.finish() // This might be redundant if purchaseProduct handles it
            isSubscriber = await hasActiveEntitlement()
        }
    }
    
    /// Scans the current receipt for an active auto-renewable subscription.
    private func hasActiveEntitlement() async -> Bool {
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            // Check product type and ensure it's not expired or revoked
            if transaction.productType == .autoRenewable && 
               transaction.revocationDate == nil && 
               (transaction.expirationDate == nil || transaction.expirationDate ?? .distantPast > Date()) {
                return true
            }
        }
        return false
    }
}

enum PurchaseError: Error {
    case verificationFailed
    case userCancelled
    case pending
    case unknown
} 
//
//  PurchaseManager.swift
//  Summit
//
//  Created on 2026-02-09
//

import Foundation
import Combine
import StoreKit

struct PurchaseNotice: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

@MainActor
final class PurchaseManager: ObservableObject {
    @Published private(set) var isPro: Bool = false
    @Published private(set) var product: Product?
    @Published private(set) var isProcessing = false

    // Approved non-consumable product in App Store Connect.
    private let productId = "com.mathias.summit"
    private var updatesTask: Task<Void, Never>?

    init(startAutomatically: Bool = true) {
        guard startAutomatically else { return }
        #if SUMMIT_SCREENSHOTS
        isPro = !ProcessInfo.processInfo.arguments.contains("-summit-screenshot-free")
        return
        #else
        updatesTask = listenForTransactions()
        Task {
            try? await loadProducts()
            await refreshEntitlements()
        }
        #endif
    }

    deinit {
        updatesTask?.cancel()
    }

    func loadProducts() async throws {
        let products = try await Product.products(for: [productId])
        product = products.first
    }

    func purchase() async -> PurchaseNotice? {
        guard !isProcessing else { return nil }
        isProcessing = true
        defer { isProcessing = false }
        do {
            if product == nil { try await loadProducts() }
            guard let product else {
                return PurchaseNotice(title: "Pro is unavailable", message: "The App Store couldn't load Summit Pro. Please try again later.")
            }
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await handleTransaction(transaction)
                } else {
                    return PurchaseNotice(title: "Couldn't verify purchase", message: "Summit couldn't verify this purchase with the App Store. Please try Restore purchase. If the problem continues, contact support.")
                }
            case .pending:
                return PurchaseNotice(title: "Purchase pending", message: "Your purchase is waiting for approval or payment confirmation. Pro will unlock automatically when the App Store confirms it.")
            case .userCancelled:
                return nil
            @unknown default:
                return PurchaseNotice(title: "Purchase not completed", message: "The App Store couldn't confirm your purchase. Please try again or use Restore purchase.")
            }
        } catch {
            guard !isCancellation(error) else { return nil }
            return PurchaseNotice(title: "Couldn't complete purchase", message: "Please try again. \(error.localizedDescription)")
        }
        return nil
    }

    func restorePurchases() async -> PurchaseNotice? {
        guard !isProcessing else { return nil }
        isProcessing = true
        defer { isProcessing = false }
        do {
            try await AppStore.sync()
            let verificationFailed = await refreshEntitlements()
            if isPro {
                return PurchaseNotice(title: "Purchase restored", message: "Summit Pro is available on this device.")
            }
            if verificationFailed {
                return PurchaseNotice(title: "Couldn't verify purchase", message: "Summit couldn't verify your previous purchase. Please try again later or contact support.")
            }
            return PurchaseNotice(title: "No purchase found", message: "No Summit Pro purchase was found for your Apple Account. Make sure you're using the account you originally purchased with.")
        } catch {
            guard !isCancellation(error) else { return nil }
            return PurchaseNotice(title: "Couldn't restore purchase", message: "Please try again. \(error.localizedDescription)")
        }
    }

    private func isCancellation(_ error: Error) -> Bool {
        if let error = error as? StoreKitError, case .userCancelled = error { return true }
        let nsError = error as NSError
        return nsError.domain == SKErrorDomain && nsError.code == SKError.paymentCancelled.rawValue
    }

    @discardableResult
    private func refreshEntitlements() async -> Bool {
        var hasEntitlement = false
        var verificationFailed = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else {
                if result.unsafePayloadValue.productID == productId { verificationFailed = true }
                continue
            }
            if transaction.productID == productId, transaction.revocationDate == nil {
                hasEntitlement = true
            }
        }
        isPro = hasEntitlement
        return verificationFailed
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task {
            for await result in Transaction.updates {
                guard case .verified(let transaction) = result else { continue }
                await handleTransaction(transaction)
            }
        }
    }

    private func handleTransaction(_ transaction: Transaction) async {
        guard transaction.productID == productId else { return }
        if transaction.revocationDate == nil {
            isPro = true
        } else {
            await refreshEntitlements()
        }
        await transaction.finish()
    }
}

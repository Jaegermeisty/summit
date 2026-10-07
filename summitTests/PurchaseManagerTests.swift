import XCTest
import StoreKit
import StoreKitTest
@testable import summit

@MainActor
final class PurchaseManagerTests: XCTestCase {
    private func makeSession() throws -> SKTestSession {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "SummitPurchases", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        return session
    }

    func testPurchaseFailureReturnsFeedbackAndAllowsRetry() async throws {
        let session = try makeSession()
        let manager = PurchaseManager(startAutomatically: false)
        try await manager.loadProducts()
        try await session.setSimulatedError(.generic(.notAvailableInStorefront), forAPI: .purchase)
        let failure = await manager.purchase()
        XCTAssertEqual(failure?.title, "Couldn't complete purchase")
        XCTAssertFalse(manager.isPro)
        XCTAssertFalse(manager.isProcessing)

        session.resetToDefaultState()
        session.disableDialogs = true
        let retry = await manager.purchase()
        XCTAssertNil(retry)
        XCTAssertTrue(manager.isPro)
        XCTAssertFalse(manager.isProcessing)
    }

    func testProductLoadingFailureDoesNotSilentlyReturn() async throws {
        let session = try makeSession()
        try await session.setSimulatedError(.generic(.notAvailableInStorefront), forAPI: .loadProducts)
        let manager = PurchaseManager(startAutomatically: false)
        let notice = await manager.purchase()
        XCTAssertEqual(notice?.title, "Couldn't complete purchase")
        XCTAssertFalse(manager.isPro)
        XCTAssertFalse(manager.isProcessing)
    }

    func testMissingProductReturnsUnavailableFeedback() async throws {
        let config = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "SummitPurchases", withExtension: "storekit"))
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: config)) as? [String: Any])
        json["products"] = []
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).storekit")
        try JSONSerialization.data(withJSONObject: json).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        let manager = PurchaseManager(startAutomatically: false)
        let notice = await manager.purchase()
        XCTAssertEqual(notice?.title, "Pro is unavailable")
        XCTAssertFalse(manager.isPro)
        XCTAssertFalse(manager.isProcessing)
    }

    func testUnverifiedPurchaseDoesNotUnlockPro() async throws {
        let session = try makeSession()
        try await session.setSimulatedError(.verification(.invalidSignature), forAPI: .verification)
        let manager = PurchaseManager(startAutomatically: false)
        let notice = await manager.purchase()
        XCTAssertEqual(notice?.title, "Couldn't verify purchase")
        XCTAssertFalse(manager.isPro)
    }

    func testCancellationDoesNotShowAnError() async throws {
        let session = try makeSession()
        let manager = PurchaseManager(startAutomatically: false)
        try await manager.loadProducts()
        try await session.setSimulatedError(.generic(.userCancelled), forAPI: .purchase)
        let notice = await manager.purchase()
        XCTAssertNil(notice)
        XCTAssertFalse(manager.isPro)
        XCTAssertFalse(manager.isProcessing)
    }

    func testPendingPurchaseExplainsApprovalWithoutUnlockingPro() async throws {
        let session = try makeSession()
        session.askToBuyEnabled = true
        let manager = PurchaseManager(startAutomatically: false)
        let notice = await manager.purchase()
        XCTAssertEqual(notice?.title, "Purchase pending")
        XCTAssertFalse(manager.isPro)
        XCTAssertFalse(manager.isProcessing)
    }

    func testRestoreFailureReturnsFeedback() async throws {
        let session = try makeSession()
        try await session.setSimulatedError(.generic(.notAvailableInStorefront), forAPI: .appStoreSync)
        let manager = PurchaseManager(startAutomatically: false)
        let notice = await manager.restorePurchases()
        XCTAssertEqual(notice?.title, "Couldn't restore purchase")
        XCTAssertFalse(manager.isPro)
        XCTAssertFalse(manager.isProcessing)
    }

    func testRestoreWithoutPurchaseExplainsNoPurchaseFound() async throws {
        let session = try makeSession()
        defer { session.clearTransactions() }
        let manager = PurchaseManager(startAutomatically: false)
        let notice = await manager.restorePurchases()
        XCTAssertEqual(notice?.title, "No purchase found")
        XCTAssertFalse(manager.isPro)
    }

    func testRestoreCancellationDoesNotShowAnError() async throws {
        let session = try makeSession()
        try await session.setSimulatedError(.generic(.userCancelled), forAPI: .appStoreSync)
        let manager = PurchaseManager(startAutomatically: false)
        let notice = await manager.restorePurchases()
        XCTAssertNil(notice)
        XCTAssertFalse(manager.isPro)
        XCTAssertFalse(manager.isProcessing)
    }

    func testRestoreUnlocksVerifiedPurchaseAndConfirmsSuccess() async throws {
        let session = try makeSession()
        _ = try await session.buyProduct(identifier: "com.mathias.summit")
        let manager = PurchaseManager(startAutomatically: false)
        let notice = await manager.restorePurchases()
        XCTAssertEqual(notice?.title, "Purchase restored")
        XCTAssertTrue(manager.isPro)
        XCTAssertFalse(manager.isProcessing)
    }
}

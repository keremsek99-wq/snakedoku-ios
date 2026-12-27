import XCTest
import StoreKit
import StoreKitTest
@testable import Snakedoku

/// Purchases (1.5.3): the product ids, how a product request ends, and what Restore says.
final class StoreTests: XCTestCase {
    /// The products created in App Store Connect for Purl. A new or renamed product changes
    /// this list, Config/Purl.storekit and App Store Connect together.
    private let appStoreConnectIDs = [
        "com.keremsekerci.snakedoku.noads",
        "com.keremsekerci.snakedoku.needles10",
        "com.keremsekerci.snakedoku.needles30",
        "com.keremsekerci.snakedoku.needles80",
    ]

    func testProductIDsMatchAppStoreConnect() {
        XCTAssertEqual(StoreCatalog.all, appStoreConnectIDs)
        XCTAssertEqual(Store.noAdsID, "com.keremsekerci.snakedoku.noads")
        XCTAssertEqual(Set(StoreCatalog.all).count, StoreCatalog.all.count, "duplicate id")
        for id in StoreCatalog.all {
            XCTAssertTrue(id.hasPrefix("com.keremsekerci.snakedoku."), id)
        }
    }

    func testNeedlePacksFillTheBoxByTheirName() {
        XCTAssertEqual(NeedlePack.allCases.map(\.needles), [10, 30, 80])
        for pack in NeedlePack.allCases {
            XCTAssertTrue(pack.rawValue.hasSuffix("needles\(pack.needles)"), pack.rawValue)
            XCTAssertEqual(pack.signal, "\(pack.needles)")
        }
    }

    func testOnlyMissingProductsAreAskedAgain() {
        XCTAssertEqual(StoreCatalog.missing(loaded: []), appStoreConnectIDs)
        XCTAssertEqual(StoreCatalog.missing(loaded: ["com.keremsekerci.snakedoku.noads"]),
                       Array(appStoreConnectIDs.dropFirst()))
        XCTAssertEqual(StoreCatalog.missing(loaded: Set(appStoreConnectIDs)), [])
    }

    func testAProductRequestEndsLoadedUnavailableOrUnreachable() {
        let ids = appStoreConnectIDs
        XCTAssertEqual(ProductLoad.after(requested: ids, returned: Set(ids), failed: false), .loaded)
        XCTAssertEqual(ProductLoad.after(requested: ids, returned: Set(ids.dropFirst()), failed: false), .unavailable)
        XCTAssertEqual(ProductLoad.after(requested: ids, returned: [], failed: false), .unavailable)
        XCTAssertEqual(ProductLoad.after(requested: ids, returned: [], failed: true), .unreachable)
        XCTAssertEqual(ProductLoad.after(requested: [], returned: [], failed: false), .loaded)
        XCTAssertTrue(ProductLoad.unreachable.isFailure)
        XCTAssertTrue(ProductLoad.unavailable.isFailure)
        XCTAssertFalse(ProductLoad.loading.isFailure)
        XCTAssertFalse(ProductLoad.idle.isFailure)
        XCTAssertFalse(ProductLoad.loaded.isFailure)
    }

    /// Offline and "not for sale" read differently, so a player knows whether to retry now.
    func testFailedLoadsExplainThemselvesDifferently() {
        let offline = ProductLoad.unreachable.purchaseMessage
        let missing = ProductLoad.unavailable.purchaseMessage
        XCTAssertFalse(offline.isEmpty)
        XCTAssertFalse(missing.isEmpty)
        XCTAssertNotEqual(offline, missing)
    }

    func testRestoreOutcome() {
        XCTAssertEqual(RestoreOutcome.after(syncError: nil, owned: true), .restored)
        XCTAssertEqual(RestoreOutcome.after(syncError: nil, owned: false), .nothingFound)
        XCTAssertEqual(RestoreOutcome.after(syncError: StoreKitError.userCancelled, owned: false), .cancelled)
        XCTAssertEqual(RestoreOutcome.after(syncError: StoreKitError.networkError(URLError(.notConnectedToInternet)),
                                            owned: false), .unreachable)
        // Entitlements are read even when the sync fails, and a purchase on file wins.
        XCTAssertEqual(RestoreOutcome.after(syncError: StoreKitError.networkError(URLError(.timedOut)),
                                            owned: true), .restored)
    }

    /// notfound:noads in the funnel is "Restore found no purchase", not "product not found".
    func testRestoreCountsAndMessages() {
        XCTAssertEqual(RestoreOutcome.nothingFound.signal, "notFound")
        XCTAssertEqual(FunnelBook.pair("notFound", "noads"), "notfound:noads")
        XCTAssertEqual(RestoreOutcome.restored.signal, "restored")
        XCTAssertEqual(RestoreOutcome.unreachable.signal, "restore_failed")
        XCTAssertNil(RestoreOutcome.cancelled.signal)
        XCTAssertNil(RestoreOutcome.cancelled.message)
        for outcome in [RestoreOutcome.restored, .nothingFound, .unreachable] {
            XCTAssertFalse(outcome.message?.isEmpty ?? true, "\(outcome)")
        }
        XCTAssertNotEqual(RestoreOutcome.nothingFound.message, RestoreOutcome.unreachable.message)
    }

    // MARK: Config/Purl.storekit

    private func storeKitURL() throws -> URL {
        try XCTUnwrap(Bundle(for: StoreTests.self).url(forResource: "Purl", withExtension: "storekit"),
                      "Config/Purl.storekit is not in the test bundle")
    }

    func testStoreKitConfigurationListsTheSameProducts() throws {
        let data = try Data(contentsOf: storeKitURL())
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let products = try XCTUnwrap(json["products"] as? [[String: Any]])
        var types: [String: String] = [:]
        for product in products {
            if let id = product["productID"] as? String, let type = product["type"] as? String {
                types[id] = type
            }
        }
        XCTAssertEqual(Set(types.keys), Set(StoreCatalog.all))
        XCTAssertEqual(types[StoreCatalog.noAds], "NonConsumable")
        for pack in NeedlePack.allCases {
            XCTAssertEqual(types[pack.rawValue], "Consumable", pack.rawValue)
        }
    }

    /// StoreKit Testing serves Config/Purl.storekit locally: every id the app asks for comes back.
    func testEveryProductLoadsFromTheStoreKitCatalog() async throws {
        let session: SKTestSession
        do {
            session = try SKTestSession(contentsOf: storeKitURL())
        } catch {
            throw XCTSkip("StoreKit Testing is not available here: \(error)")
        }
        session.disableDialogs = true
        session.clearTransactions()
        let products = try await Product.products(for: StoreCatalog.all)
        XCTAssertEqual(Set(products.map(\.id)), Set(StoreCatalog.all))
        XCTAssertEqual(products.first { $0.id == StoreCatalog.noAds }?.type, .nonConsumable)
        for pack in NeedlePack.allCases {
            XCTAssertEqual(products.first { $0.id == pack.rawValue }?.type, .consumable, pack.rawValue)
        }
    }
}

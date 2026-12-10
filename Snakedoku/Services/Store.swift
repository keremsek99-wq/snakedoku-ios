import Foundation
import StoreKit

/// When interstitials may show. Kept free of the ad SDK so it can be tested.
///
/// An interstitial comes after a solved level, before its patch card (never after the
/// card's Next button), from level 11 on, at most once every two levels and two
/// minutes. A rewarded ad the player chose to watch restarts the two minutes.
enum AdPolicy {
    static let firstInterstitialLevel = 11
    static let interstitialGap: TimeInterval = 120
    static let levelsBetweenInterstitials = 2
    /// Google treats a loaded ad as expired after an hour; drop it a little earlier.
    static let adLifetime: TimeInterval = 55 * 60
    /// The patch screen offers "Remove ads" once, after this many interstitials.
    static let noAdsOfferAfter = 3

    static func interstitialAllowed(level: Int, noAds: Bool, secondsSinceLast: TimeInterval,
                                    levelsSinceLast: Int) -> Bool {
        !noAds && level >= firstInterstitialLevel && secondsSinceLast >= interstitialGap
            && levelsSinceLast >= levelsBetweenInterstitials
    }

    /// Interstitials load only once the player is a level away from the first one.
    static func preloadsInterstitial(level: Int, noAds: Bool) -> Bool {
        !noAds && level >= firstInterstitialLevel - 1
    }

    static func isFresh(loadedAt: Date, now: Date = Date()) -> Bool {
        now.timeIntervalSince(loadedAt) < adLifetime
    }
}

/// The one-time "Remove ads" card on the patch screen, shown after the player's third
/// interstitial (lifetime, on this device).
enum NoAdsOffer {
    private static let seenKey = "interstitialsSeen"
    private static let offeredKey = "noAdsOffered"

    static var interstitialsSeen: Int { UserDefaults.standard.integer(forKey: seenKey) }

    static func countInterstitial() {
        UserDefaults.standard.set(interstitialsSeen + 1, forKey: seenKey)
    }

    static var isDue: Bool {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "noAdsOffer") { return true }
        #endif
        return !UserDefaults.standard.bool(forKey: offeredKey) && interstitialsSeen >= AdPolicy.noAdsOfferAfter
    }

    static func markOffered() {
        UserDefaults.standard.set(true, forKey: offeredKey)
    }
}

/// The one-time "No Ads" purchase (StoreKit 2). Removes interstitials, and needle
/// boxes open without an ad (three a day, then the optional ad as for everyone).
@MainActor
final class Store: ObservableObject {
    static let shared = Store()
    nonisolated static let noAdsID = "com.keremsekerci.snakedoku.noads"
    private static let ownedKey = "noAdsOwned"

    @Published private(set) var noAds: Bool
    @Published private(set) var product: Product? = nil
    @Published private(set) var busy = false
    @Published var message: String? = nil

    private var updates: Task<Void, Never>? = nil

    init() {
        noAds = Store.debugOwned || UserDefaults.standard.bool(forKey: Store.ownedKey)
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                await self?.handle(result)
            }
        }
        Task { await refresh() }
    }

    /// Price as the App Store shows it; a fallback while the store is unreachable.
    /// Local storefront price; nil until the App Store answers (no guessed currency).
    var priceText: String? { product?.displayPrice }

    /// "Remove ads · ₺149,99", or just "Remove ads" while the price is unknown.
    var removeAdsTitle: String {
        guard let price = priceText else { return String(localized: "Remove ads") }
        return String(localized: "Remove ads · \(price)")
    }

    func refresh() async {
        if product == nil {
            product = try? await Product.products(for: [Store.noAdsID]).first
        }
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result, transaction.productID == Store.noAdsID,
               transaction.revocationDate == nil {
                owned = true
            }
        }
        // Only clear the saved flag when the store answered, so offline launches keep it.
        if owned || product != nil { setOwned(owned) }
    }

    func buy() async {
        message = nil
        if product == nil { await refresh() }
        guard let product else {
            message = String(localized: "The App Store can't be reached right now. Try again in a moment.")
            return
        }
        busy = true
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                await handle(verification)
            case .userCancelled, .pending:
                break
            @unknown default:
                break
            }
        } catch {
            Track.noAds("failed")
            message = String(localized: "The purchase didn't go through. Nothing was charged.")
        }
    }

    func restore() async {
        message = nil
        busy = true
        defer { busy = false }
        try? await AppStore.sync()
        await refresh()
        Track.noAds(noAds ? "restored" : "notFound")
        message = noAds ? String(localized: "Ads are off on this device.") : String(localized: "No purchase to restore for this Apple ID.")
    }

    private func handle(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let transaction) = result else { return }
        if transaction.productID == Store.noAdsID {
            setOwned(transaction.revocationDate == nil)
            if transaction.revocationDate == nil && transaction.purchaseDate.timeIntervalSinceNow > -60 {
                Track.noAds("bought")
            }
        }
        await transaction.finish()
    }

    /// CI screenshots: `-noAdsOwned YES` shows an owner's screens even when the
    /// simulator reaches the App Store sandbox and finds no purchase.
    private static var debugOwned: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-noAdsOwned")
        #else
        return false
        #endif
    }

    private func setOwned(_ owned: Bool) {
        noAds = owned || Store.debugOwned
        UserDefaults.standard.set(owned, forKey: Store.ownedKey)
    }
}

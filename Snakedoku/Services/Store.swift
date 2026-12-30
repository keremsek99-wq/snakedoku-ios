import Foundation
import StoreKit

/// When interstitials may show. Kept free of the ad SDK so it can be tested.
///
/// 1.3.1 rule (replaces the 09.12 one): an interstitial comes AFTER the patch card,
/// when the player taps Next, never in the first 10 levels, and at least 90 seconds
/// and 3 finished levels after the previous full-screen ad. A rewarded ad the player
/// chose to watch restarts the clock. The thresholds come from `RemoteValues`, so they
/// can be tuned without a release; the first-10-levels rule cannot be loosened.
enum AdPolicy {
    static var firstInterstitialLevel: Int { RemoteValues.current.firstInterstitialLevel }
    static var interstitialGap: TimeInterval { RemoteValues.current.interstitialMinSeconds }
    static var levelsBetweenInterstitials: Int { RemoteValues.current.interstitialMinLevels }
    /// Google treats a loaded ad as expired after an hour; drop it a little earlier.
    static let adLifetime: TimeInterval = 55 * 60
    /// The patch screen offers "Remove ads" once, after this many interstitials.
    static var noAdsOfferAfter: Int { RemoteValues.current.noAdsOfferAfter }

    static func interstitialAllowed(level: Int, noAds: Bool, secondsSinceLast: TimeInterval,
                                    levelsSinceLast: Int, values: RemoteValues = .current) -> Bool {
        let v = values.clamped()
        return !noAds && level >= v.firstInterstitialLevel && secondsSinceLast >= v.interstitialMinSeconds
            && levelsSinceLast >= v.interstitialMinLevels
    }

    /// Interstitials load only once the player is a level away from the first one.
    static func preloadsInterstitial(level: Int, noAds: Bool, values: RemoteValues = .current) -> Bool {
        !noAds && level >= values.clamped().firstInterstitialLevel - 1
    }

    static func isFresh(loadedAt: Date, now: Date = Date()) -> Bool {
        now.timeIntervalSince(loadedAt) < adLifetime
    }

    /// The player's App Tracking Transparency choice. Kept free of that framework so tests can cover it.
    enum TrackingConsent: Equatable {
        case notDetermined, denied, authorized

        /// For the privacy log (denied also covers a device that restricts tracking).
        var logName: String {
            switch self {
            case .notDetermined: return "notDetermined"
            case .denied: return "denied"
            case .authorized: return "authorized"
            }
        }
    }

    /// The ad SDK stays off until the system prompt has a decision.
    static func mayStartAds(tracking: TrackingConsent) -> Bool {
        tracking != .notDetermined
    }

    /// Personalized ads only after Allow. A denial stays non-personalized.
    static func allowsPersonalizedAds(tracking: TrackingConsent) -> Bool {
        tracking == .authorized
    }

    // MARK: Startup order (1.5.3)
    //
    // App Review (30.12.2026, 1.5.2) could not find the tracking prompt: 1.3.1 kept every
    // question out of the first session and asked only when ads came near. From 1.5.3 the
    // questions come on the first launch, once the first screen has settled, in this order:
    // Google consent (UMP, only where the law requires it), then the iOS tracking prompt,
    // then the ad SDK. Nothing that tracks runs before the tracking answer. The first-session
    // ad rules stay: no interstitials in the first levels, the first session's rewards are free.

    /// Seconds between the first screen appearing and the first dialog.
    static let promptSettleSeconds: Double = 1.2

    /// The longest a startup round waits for Google's consent step before trying the ad SDK.
    /// The tracking prompt never waits for Google: it comes first. This only keeps a request that
    /// never answers (no network, a form that never loads) from holding the round open.
    static let consentTimeoutSeconds: Double = 8

    enum StartupStep: Equatable {
        /// Show the iOS tracking prompt.
        case askTracking
        /// Ask Google for consent info and show its form where required (at most `consentTimeoutSeconds`).
        case updateConsent
        /// Start the ad SDK (it still needs consent that allows ad requests).
        case startAds
        case done
    }

    /// The next thing to do. The tracking prompt comes first and needs nothing from Google: in
    /// CI on 30.12.2026 the prompt waited for Google's consent answer, the answer never came and
    /// the prompt never showed. Google's consent step and the SDK come only after the answer.
    /// There is deliberately no first-session input: nothing waits for a later session or the first ad.
    /// - consentAsked: Google's consent step ran in this round (answered, failed or timed out).
    static func nextStartupStep(tracking: TrackingConsent, consentAsked: Bool, started: Bool) -> StartupStep {
        if started { return .done }
        if tracking == .notDetermined { return .askTracking }
        if !consentAsked { return .updateConsent }
        return .startAds
    }

    /// iOS drops the tracking dialog unless the app is active, its scene is in the
    /// foreground, a window is up and no screen is mid-transition (e.g. the consent form
    /// closing). On iPad the scene check matters: the app can be active before its scene is.
    static func readyForSystemPrompt(appActive: Bool, sceneForegroundActive: Bool,
                                     hasWindow: Bool, transitioning: Bool) -> Bool {
        appActive && sceneForegroundActive && hasWindow && !transitioning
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

/// Needle packs (1.3): consumable purchases. Each transaction fills the needle box once.
enum NeedlePack: String, CaseIterable, Identifiable {
    case small = "com.keremsekerci.snakedoku.needles10"
    case medium = "com.keremsekerci.snakedoku.needles30"
    case large = "com.keremsekerci.snakedoku.needles80"

    var id: String { rawValue }

    var needles: Int {
        switch self {
        case .small: return 10
        case .medium: return 30
        case .large: return 80
        }
    }

    /// Short name for signals: 10, 30, 80.
    var signal: String { "\(needles)" }
}

/// Every product Purl sells, with the ids created in App Store Connect.
/// StoreTests pins this list and checks it against Config/Purl.storekit.
enum StoreCatalog {
    static let noAds = "com.keremsekerci.snakedoku.noads"
    static var all: [String] { [noAds] + NeedlePack.allCases.map(\.rawValue) }

    /// The ids still to ask the App Store for, in catalog order.
    static func missing(loaded: Set<String>) -> [String] {
        all.filter { !loaded.contains($0) }
    }
}

/// Where the product list stands. Kept free of StoreKit objects so tests can cover it.
enum ProductLoad: Equatable {
    case idle, loading, loaded
    /// The App Store could not be reached: offline, a timeout or a store error.
    case unreachable
    /// The App Store answered without a product we asked for (not for sale here yet, or a wrong id).
    case unavailable

    static func after(requested: [String], returned: Set<String>, failed: Bool) -> ProductLoad {
        if failed { return .unreachable }
        return requested.allSatisfy(returned.contains) ? .loaded : .unavailable
    }

    var isFailure: Bool { self == .unreachable || self == .unavailable }

    /// What the player reads when a purchase can't start.
    var purchaseMessage: String {
        switch self {
        case .unavailable:
            return String(localized: "This purchase isn't available right now. Try again later.")
        default:
            return String(localized: "The App Store can't be reached right now. Try again in a moment.")
        }
    }
}

/// What "Restore purchase" ends in. Kept free of StoreKit objects so tests can cover it.
enum RestoreOutcome: Equatable {
    case restored, nothingFound, cancelled, unreachable

    static func after(syncError: Error?, owned: Bool) -> RestoreOutcome {
        if owned { return .restored }
        guard let syncError else { return .nothingFound }
        if let storeError = syncError as? StoreKitError, case .userCancelled = storeError { return .cancelled }
        return .unreachable
    }

    /// Funnel step for `purchase`. "notFound" (sent as notfound:noads) has meant
    /// "restore asked the App Store and found no No Ads purchase" since 1.1; it is not
    /// "product not found". A cancelled Apple ID sign-in is not counted.
    var signal: String? {
        switch self {
        case .restored: return "restored"
        case .nothingFound: return "notFound"
        case .unreachable: return "restore_failed"
        case .cancelled: return nil
        }
    }

    var message: String? {
        switch self {
        case .restored: return String(localized: "Ads are off on this device.")
        case .nothingFound: return String(localized: "No purchase to restore for this Apple ID.")
        case .unreachable: return String(localized: "The App Store can't be reached right now. Try again in a moment.")
        case .cancelled: return nil
        }
    }
}

/// The one-time "No Ads" purchase (StoreKit 2). Removes interstitials, and needle
/// boxes open without an ad (three a day, then the optional ad as for everyone).
/// Also sells needle packs, which are delivered to the ProgressStore once attached.
@MainActor
final class Store: ObservableObject {
    static let shared = Store()
    nonisolated static let noAdsID = StoreCatalog.noAds
    private static let ownedKey = "noAdsOwned"

    @Published private(set) var noAds: Bool
    @Published private(set) var product: Product? = nil
    /// Needle pack products by id, once the App Store answers.
    @Published private(set) var needleProducts: [String: Product] = [:]
    /// The last product request: loading, loaded, or why it failed.
    @Published private(set) var loadState: ProductLoad = .idle
    /// The pack being bought, for its button's spinner.
    @Published private(set) var buyingPack: NeedlePack? = nil
    /// Where bought needles go. Until it is attached, needle transactions stay
    /// unfinished, so StoreKit hands them over again later.
    private weak var progress: ProgressStore? = nil
    @Published private(set) var busy = false
    @Published var message: String? = nil

    private var updates: Task<Void, Never>? = nil
    /// The product request in flight; callers meanwhile wait for it instead of starting another.
    private var loading: Task<Void, Never>? = nil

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

    /// Connects the needle box and delivers any needle purchase that wasn't delivered yet.
    func attach(_ progress: ProgressStore) {
        guard self.progress !== progress else { return }
        self.progress = progress
        Task {
            for await result in Transaction.unfinished {
                await handle(result)
            }
        }
    }

    func price(of pack: NeedlePack) -> String? {
        needleProducts[pack.rawValue]?.displayPrice
    }

    /// The No Ads product's own state: loaded once it is here, else the last request's.
    var noAdsLoad: ProductLoad { product != nil ? .loaded : loadState }

    func load(of pack: NeedlePack) -> ProductLoad {
        needleProducts[pack.rawValue] != nil ? .loaded : loadState
    }

    /// Spinners while the App Store is asked. CI screenshots keep the plain buttons.
    func isLoading(_ state: ProductLoad) -> Bool {
        state == .loading && !Ads.screenshotMode
    }

    /// Shown under the No Ads button when its product could not be loaded; tapping the
    /// button asks again.
    var noAdsHint: String? {
        guard product == nil, loadState.isFailure, !Ads.screenshotMode else { return nil }
        return loadState.purchaseMessage
    }

    /// Shown under the needle packs when one of them could not be loaded.
    var needlesHint: String? {
        guard NeedlePack.allCases.contains(where: { needleProducts[$0.rawValue] == nil }),
              loadState.isFailure, !Ads.screenshotMode else { return nil }
        return loadState.purchaseMessage
    }

    private var loadedIDs: Set<String> {
        var ids = Set(needleProducts.keys)
        if let product { ids.insert(product.id) }
        return ids
    }

    /// Asks the App Store for every product not loaded yet. Safe to call often: a call
    /// made while a request runs waits for that request.
    func loadProducts() async {
        if let loading {
            await loading.value
            return
        }
        let ids = StoreCatalog.missing(loaded: loadedIDs)
        guard !ids.isEmpty else {
            loadState = .loaded
            return
        }
        loadState = .loading
        let request = Task { @MainActor in
            var returned = Set<String>()
            var failed = false
            do {
                for item in try await Product.products(for: ids) {
                    returned.insert(item.id)
                    if item.id == Store.noAdsID {
                        self.product = item
                    } else {
                        self.needleProducts[item.id] = item
                    }
                }
            } catch {
                failed = true
            }
            self.loadState = ProductLoad.after(requested: ids, returned: returned, failed: failed)
        }
        loading = request
        await request.value
        loading = nil
    }

    func refresh() async {
        await loadProducts()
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
        Track.purchase("tapped", product: "noads")
        // Busy from the tap, so the button shows a spinner while a missing product loads.
        busy = true
        defer { busy = false }
        if product == nil { await loadProducts() }
        guard let product else {
            Track.purchase("unavailable", product: "noads")
            message = noAdsLoad.purchaseMessage
            return
        }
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
            Track.purchase("failed", product: "noads")
            message = String(localized: "The purchase didn't go through. Nothing was charged.")
        }
    }

    func buy(_ pack: NeedlePack) async {
        message = nil
        Track.purchase("tapped", product: "needles\(pack.signal)")
        buyingPack = pack
        defer { buyingPack = nil }
        if needleProducts[pack.rawValue] == nil { await loadProducts() }
        guard let item = needleProducts[pack.rawValue] else {
            Track.purchase("unavailable", product: "needles\(pack.signal)")
            message = load(of: pack).purchaseMessage
            return
        }
        do {
            switch try await item.purchase() {
            case .success(let verification):
                await handle(verification)
            case .userCancelled, .pending:
                break
            @unknown default:
                break
            }
        } catch {
            Track.purchase("failed", product: "needles\(pack.signal)")
            message = String(localized: "The purchase didn't go through. Nothing was charged.")
        }
    }

    /// Returns what happened so a caller without a message line (Settings) can show it.
    @discardableResult
    func restore() async -> RestoreOutcome {
        message = nil
        busy = true
        defer { busy = false }
        var syncError: Error? = nil
        do {
            try await AppStore.sync()
        } catch {
            syncError = error
        }
        await refresh()
        let outcome = RestoreOutcome.after(syncError: syncError, owned: noAds)
        if let signal = outcome.signal { Track.purchase(signal, product: "noads") }
        message = outcome.message
        return outcome
    }

    private func handle(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let transaction) = result else { return }
        if let pack = NeedlePack(rawValue: transaction.productID) {
            // Refunded packs are not taken back: the needles may already be used.
            guard transaction.revocationDate == nil else {
                await transaction.finish()
                return
            }
            guard let progress else { return }  // delivered after attach()
            if progress.addPurchasedNeedles(pack.needles, transaction: String(transaction.id)) {
                Track.purchase("bought", product: "needles\(pack.signal)")
            }
            await transaction.finish()
            return
        }
        if transaction.productID == Store.noAdsID {
            setOwned(transaction.revocationDate == nil)
            if transaction.revocationDate == nil && transaction.purchaseDate.timeIntervalSinceNow > -60 {
                Track.purchase("bought", product: "noads")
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


/// What a startup round needs from the platform: the iOS tracking dialog, Google's consent step
/// and the ad SDK. `Ads` is the real one; tests pass a fake (Google never answering, iOS dropping
/// the dialog) and check the order. No Google import here.
@MainActor
protocol AdStartupHost: AnyObject {
    var trackingConsent: AdPolicy.TrackingConsent { get }
    var isStarted: Bool { get }
    /// Shows the tracking prompt; true once there is an answer.
    func requestTrackingIfNeeded() async -> Bool
    /// Google's consent step. Calls `done` when it is over (true: consent info updated); may never call it.
    func requestConsent(_ done: @escaping @MainActor @Sendable (Bool) -> Void)
    /// Starts the ad SDK if consent and the tracking answer allow it.
    func startIfAllowed()
}

/// One startup round, in `AdPolicy.nextStartupStep` order: tracking prompt, Google's consent step
/// (bounded by `consentTimeoutSeconds`), the ad SDK.
enum AdStartup {
    enum ConsentResult: Equatable { case updated, failed, timedOut }

    /// Returns the step the round stopped at: `.askTracking` when iOS did not show the prompt
    /// (the next foreground or level asks again), `.startAds` when the SDK start was tried.
    @MainActor
    static func run(_ host: any AdStartupHost,
                    consentTimeout: Double = AdPolicy.consentTimeoutSeconds) async -> AdPolicy.StartupStep {
        var consentAsked = false
        while true {
            switch AdPolicy.nextStartupStep(tracking: host.trackingConsent, consentAsked: consentAsked,
                                            started: host.isStarted) {
            case .askTracking:
                guard await host.requestTrackingIfNeeded() else { return .askTracking }
            case .updateConsent:
                consentAsked = true
                _ = await consent(host, timeout: consentTimeout)
            case .startAds:
                host.startIfAllowed()
                return .startAds
            case .done:
                return .done
            }
        }
    }

    /// Google's consent step, or `timedOut` after `timeout` seconds if it has not answered.
    @MainActor
    static func consent(_ host: any AdStartupHost, timeout: Double) async -> ConsentResult {
        await withCheckedContinuation { (continuation: CheckedContinuation<ConsentResult, Never>) in
            let once = FirstOnly()
            host.requestConsent { updated in
                once.run { continuation.resume(returning: updated ? .updated : .failed) }
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                once.run { continuation.resume(returning: .timedOut) }
            }
        }
    }
}

/// Runs only the first closure handed to it: Google's answer and the timeout race. Used on the main actor only.
private final class FirstOnly: @unchecked Sendable {
    private var done = false
    func run(_ body: () -> Void) {
        guard !done else { return }
        done = true
        body()
    }
}

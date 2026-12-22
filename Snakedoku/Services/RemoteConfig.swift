import Foundation

/// Numbers that can change without an App Store release (1.3.1).
///
/// The app reads `Config/remote.json` from this repository's main branch, so a change
/// is a pull request like any other. The file is fetched once per launch, cached on the
/// device and clamped to safe ranges; with no network or a bad file the shipped
/// defaults below apply. Whatever the file says, interstitials never come in the
/// first 10 levels.
struct RemoteValues: Codable, Equatable {
    /// First level whose finished patch can be followed by an interstitial.
    var firstInterstitialLevel = 11
    /// At least this many seconds between two full-screen ads.
    var interstitialMinSeconds: Double = 90
    /// And at least this many finished levels.
    var interstitialMinLevels = 3
    /// The patch card offers "Remove ads" once, after this many interstitials.
    var noAdsOfferAfter = 3
    /// 1.5: the gold thread pays needles at 3, 5 and every 10.
    var goldThreadNeedles = true
    /// 1.5: after a tangle with the gold thread at 3 or more, a rewarded ad can bring the spool back.
    var spoolRestoreAd = true
    /// 1.5.1: a patch finished with help snaps the gold thread instead of holding it.
    var assistBreaksThread = false

    static let standard = RemoteValues()

    enum CodingKeys: String, CodingKey {
        case firstInterstitialLevel, interstitialMinSeconds, interstitialMinLevels, noAdsOfferAfter
        case goldThreadNeedles, spoolRestoreAd, assistBreaksThread
    }

    init() {}

    /// Missing keys keep their defaults, so the file can list only what changes.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = RemoteValues.standard
        firstInterstitialLevel = try c.decodeIfPresent(Int.self, forKey: .firstInterstitialLevel) ?? d.firstInterstitialLevel
        interstitialMinSeconds = try c.decodeIfPresent(Double.self, forKey: .interstitialMinSeconds) ?? d.interstitialMinSeconds
        interstitialMinLevels = try c.decodeIfPresent(Int.self, forKey: .interstitialMinLevels) ?? d.interstitialMinLevels
        noAdsOfferAfter = try c.decodeIfPresent(Int.self, forKey: .noAdsOfferAfter) ?? d.noAdsOfferAfter
        goldThreadNeedles = try c.decodeIfPresent(Bool.self, forKey: .goldThreadNeedles) ?? d.goldThreadNeedles
        spoolRestoreAd = try c.decodeIfPresent(Bool.self, forKey: .spoolRestoreAd) ?? d.spoolRestoreAd
        assistBreaksThread = try c.decodeIfPresent(Bool.self, forKey: .assistBreaksThread) ?? d.assistBreaksThread
    }

    /// The ranges a remote file may move within.
    func clamped() -> RemoteValues {
        var v = self
        v.firstInterstitialLevel = min(max(firstInterstitialLevel, 11), 200)
        v.interstitialMinSeconds = min(max(interstitialMinSeconds, 60), 900)
        v.interstitialMinLevels = min(max(interstitialMinLevels, 2), 20)
        v.noAdsOfferAfter = min(max(noAdsOfferAfter, 1), 30)
        return v
    }

    /// The values in force: the last good file from the server, else the defaults.
    static var current: RemoteValues {
        guard let data = UserDefaults.standard.data(forKey: RemoteConfig.cacheKey),
              let cached = try? JSONDecoder().decode(RemoteValues.self, from: data) else { return .standard }
        return cached.clamped()
    }
}

enum RemoteConfig {
    static let cacheKey = "remoteConfig"
    static let url = URL(string: "https://raw.githubusercontent.com/keremsek99-wq/snakedoku-ios/main/Config/remote.json")!

    /// Once per launch. Keeps the cached file when the new one can't be read.
    static func refresh() {
        // Not under unit tests (the app is their host).
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-seedState") { return }
        #endif
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        URLSession.shared.dataTask(with: request) { data, response, _ in
            guard let data, (response as? HTTPURLResponse)?.statusCode == 200,
                  (try? JSONDecoder().decode(RemoteValues.self, from: data)) != nil else { return }
            UserDefaults.standard.set(data, forKey: cacheKey)
        }.resume()
    }
}

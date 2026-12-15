import XCTest
@testable import Snakedoku

/// 1.3.1: the first session asks nothing, sessions are counted from launches and long
/// breaks, and remote ad numbers stay inside safe ranges.
final class FirstSessionTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: "FirstSessionTests")
        defaults.removePersistentDomain(forName: "FirstSessionTests")
    }

    func testNewPlayerStartsInSessionOne() {
        PlaySession.coldLaunch(levelsSolved: 0, defaults: defaults)
        XCTAssertEqual(defaults.integer(forKey: PlaySession.countKey), 1)
    }

    func testUpdatingPlayerIsPastTheFirstSession() {
        PlaySession.coldLaunch(levelsSolved: 40, defaults: defaults)
        XCTAssertEqual(defaults.integer(forKey: PlaySession.countKey), 2)
    }

    func testShortBreakKeepsTheSession() {
        PlaySession.coldLaunch(levelsSolved: 0, defaults: defaults)
        let t = Date()
        PlaySession.wentToBackground(now: t, defaults: defaults)
        PlaySession.becameActive(now: t.addingTimeInterval(10 * 60), defaults: defaults)
        XCTAssertEqual(defaults.integer(forKey: PlaySession.countKey), 1)
    }

    func testLongBreakStartsANewSession() {
        PlaySession.coldLaunch(levelsSolved: 0, defaults: defaults)
        let t = Date()
        PlaySession.wentToBackground(now: t, defaults: defaults)
        PlaySession.becameActive(now: t.addingTimeInterval(31 * 60), defaults: defaults)
        XCTAssertEqual(defaults.integer(forKey: PlaySession.countKey), 2)
    }

    func testSecondColdLaunchIsANewSession() {
        PlaySession.coldLaunch(levelsSolved: 0, defaults: defaults)
        PlaySession.coldLaunch(levelsSolved: 1, defaults: defaults)
        XCTAssertEqual(defaults.integer(forKey: PlaySession.countKey), 2)
    }

    func testRemoteValuesDefaults() {
        let v = RemoteValues.standard
        XCTAssertEqual(v.firstInterstitialLevel, 11)
        XCTAssertEqual(v.interstitialMinSeconds, 90)
        XCTAssertEqual(v.interstitialMinLevels, 3)
    }

    /// A remote file can never bring interstitials into the first 10 levels or make them dense.
    func testRemoteValuesAreClamped() throws {
        let json = #"{"firstInterstitialLevel": 2, "interstitialMinSeconds": 5, "interstitialMinLevels": 0}"#
        let v = try JSONDecoder().decode(RemoteValues.self, from: Data(json.utf8)).clamped()
        XCTAssertEqual(v.firstInterstitialLevel, 11)
        XCTAssertEqual(v.interstitialMinSeconds, 60)
        XCTAssertEqual(v.interstitialMinLevels, 2)
        XCTAssertFalse(AdPolicy.interstitialAllowed(level: 10, noAds: false, secondsSinceLast: 999,
                                                    levelsSinceLast: 9, values: v))
    }

    func testRemoteFileMayListOnlyWhatChanges() throws {
        let v = try JSONDecoder().decode(RemoteValues.self, from: Data(#"{"interstitialMinSeconds": 120}"#.utf8))
        XCTAssertEqual(v.interstitialMinSeconds, 120)
        XCTAssertEqual(v.firstInterstitialLevel, 11)
        XCTAssertEqual(v.interstitialMinLevels, 3)
    }

    /// The file in the repo, which the app reads from main, decodes to the shipped defaults.
    func testRepoConfigMatchesDefaults() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("config/remote.json")
        let data = try Data(contentsOf: url)
        XCTAssertEqual(try JSONDecoder().decode(RemoteValues.self, from: data), RemoteValues.standard)
    }
}

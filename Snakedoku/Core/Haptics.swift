import UIKit

enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let notify = UINotificationFeedbackGenerator()

    static var enabled: Bool {
        UserDefaults.standard.object(forKey: AppSettings.hapticsKey) as? Bool ?? true
    }

    static func step() { if enabled { light.impactOccurred(intensity: 0.45) } }
    static func number() { if enabled { rigid.impactOccurred(intensity: 0.9) } }
    static func blocked() { if enabled { notify.notificationOccurred(.warning) } }
    static func tangled() { if enabled { notify.notificationOccurred(.error) } }
    static func solved() { if enabled { notify.notificationOccurred(.success) } }
}

/// Public pages, served from the repo's gh-pages branch.
enum AppLinks {
    static let site = URL(string: "https://keremsek99-wq.github.io/snakedoku-ios/")!
    static let privacy = URL(string: "https://keremsek99-wq.github.io/snakedoku-ios/privacy.html")!
    static let terms = URL(string: "https://keremsek99-wq.github.io/snakedoku-ios/terms.html")!
    static let support = URL(string: "https://keremsek99-wq.github.io/snakedoku-ios/support.html")!
    static let appStore = URL(string: "https://apps.apple.com/app/id6843124768")!
    static let writeReview = URL(string: "https://apps.apple.com/app/id6843124768?action=write-review")!
}

enum AppSettings {
    static let soundKey = "soundOn"
    static let hapticsKey = "hapticsOn"
}

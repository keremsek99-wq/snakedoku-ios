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

enum AppSettings {
    static let soundKey = "soundOn"
    static let hapticsKey = "hapticsOn"
}

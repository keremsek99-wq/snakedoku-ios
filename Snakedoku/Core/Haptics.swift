import UIKit

enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let notify = UINotificationFeedbackGenerator()

    static func step() { light.impactOccurred(intensity: 0.45) }
    static func number() { rigid.impactOccurred(intensity: 0.9) }
    static func blocked() { notify.notificationOccurred(.warning) }
    static func solved() { notify.notificationOccurred(.success) }
}

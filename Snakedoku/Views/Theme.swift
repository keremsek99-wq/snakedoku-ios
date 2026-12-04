import SwiftUI
import UIKit

enum Theme {
    static let paper = Color(light: 0xF5EFE3, dark: 0x121417)
    static let board = Color(light: 0xFFFCF5, dark: 0x1C1F24)
    static let grid = Color(light: 0xE6DDCB, dark: 0x2B2F36)
    static let wall = Color(light: 0x3B2F24, dark: 0xEDE4D3)
    static let ink = Color(light: 0x22201C, dark: 0xF2EEE6)
    static let quiet = Color(light: 0x7A7264, dark: 0x9A958C)
    static let card = Color(light: 0xFFFFFF, dark: 0x1C1F24)

    static let snake = Color(hex: 0x2E9E62)
    static let snakeDark = Color(hex: 0x1B6E43)
    static let snakeBelly = Color(hex: 0xA6E5BD)
    static let fruit = Color(hex: 0xE4533A)
    static let hint = Color(hex: 0xF2B632)
}

extension Color {
    init(hex: UInt32) {
        self.init(uiColor: UIColor(hex: hex))
    }

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255
        let g = CGFloat((hex >> 8) & 0xFF) / 255
        let b = CGFloat(hex & 0xFF) / 255
        self.init(red: r, green: g, blue: b, alpha: 1)
    }
}

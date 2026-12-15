import SwiftUI
import UIKit

/// Purl's look: warm linen, terracotta yarn, mustard buttons, indigo seams.
enum Theme {
    static let paper = Color(hex: 0xF7F1E6)
    static let card = Color(hex: 0xFFFBF4)
    static let linen = Color(hex: 0xEFE4D2)
    static let linenDeep = Color(hex: 0xE9DCC6)
    static let grid = Color(hex: 0xE2D3BA)
    static let hole = Color(hex: 0xC9B796)
    static let dash = Color(hex: 0xCDBB9C)
    static let ink = Color(hex: 0x2B2420)
    static let quiet = Color(hex: 0x6E5F50)

    static let yarn = Color(hex: 0xC8553D)
    static let yarnDark = Color(hex: 0x9C3E2B)
    static let yarnLight = Color(hex: 0xE58A6E)
    static let blush = Color(hex: 0xF6E3D6)

    static let button = Color(hex: 0xD9A441)
    static let buttonDark = Color(hex: 0xA87A22)
    static let buttonText = Color(hex: 0x3A2A12)
    static let sewn = Color(hex: 0x2F4B7C)
    static let sewnDark = Color(hex: 0x1E3256)
    static let seam = Color(hex: 0x2F4B7C)

    static let sage = Color(hex: 0x7E9F7A)
    static let sageDark = Color(hex: 0x5F7D5B)
    static let rose = Color(hex: 0xD98C8C)
    static let needle = Color(hex: 0x9AA3AD)
    static let thread = Color(hex: 0xFFF8EC)
    static let kitten = Color(hex: 0xD9995A)
    static let kittenStripe = Color(hex: 0xB87A3C)
    static let skin = Color(hex: 0xE8B996)
    static let night = Color(hex: 0x1E2A44)
    static let wood = Color(hex: 0x8C5A3C)

    /// Headlines: the system serif (New York) carries the storybook feel.
    static func title(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .serif)
    }

    /// Interface and numbers: SF Rounded.
    static func ui(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(uiColor: UIColor(hex: hex))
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

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    var height: CGFloat = 64

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.ui(20, .heavy))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Theme.yarn)
                    .shadow(color: Theme.yarnDark, radius: 0, x: 0, y: configuration.isPressed ? 1 : 4)
            )
            .offset(y: configuration.isPressed ? 3 : 0)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var height: CGFloat = 52

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.ui(16, .bold))
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.grid, lineWidth: 2))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// 44 pt round button for top bars.
struct TopBarButton: View {
    let symbol: String
    let label: LocalizedStringKey
    var dot = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                .background(Theme.card, in: Circle())
                .overlay(alignment: .topTrailing) {
                    if dot {
                        Circle().fill(Theme.yarn).frame(width: 10, height: 10).offset(x: -6, y: 6)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// 64 pt round control under the board.
struct RoundControl<Icon: View>: View {
    let label: LocalizedStringKey
    var badge: String? = nil
    let action: () -> Void
    @ViewBuilder let icon: Icon

    @Environment(\.isEnabled) var isEnabled

    var body: some View {
        Button(action: action) {
            icon
                .foregroundStyle(Theme.ink)
                .frame(width: 64, height: 64)
                .background(Theme.card, in: Circle())
                .overlay(Circle().stroke(Theme.grid, lineWidth: 2))
                .overlay(alignment: .topTrailing) {
                    if let badge {
                        // Counts up when needles arrive (1.3.1).
                        Text(badge)
                            .font(Theme.ui(13, .heavy))
                            .foregroundStyle(.white)
                            .contentTransition(.numericText())
                            .animation(.spring(response: 0.5, dampingFraction: 0.7), value: badge)
                            .padding(.horizontal, 6)
                            .frame(minWidth: 22, minHeight: 22)
                            .background(Theme.sewn, in: Capsule())
                            .offset(x: 4, y: -4)
                    }
                }
                .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// A thread spool: full (terracotta) or used (outline).
struct SpoolIcon: View {
    let full: Bool
    var size: CGFloat = 24
    var yarn: Yarn = .terracotta

    var body: some View {
        Canvas { context, s in
            let k = s.width / 24
            var flanges = Path()
            flanges.move(to: CGPoint(x: 6 * k, y: 3 * k))
            flanges.addLine(to: CGPoint(x: 18 * k, y: 3 * k))
            flanges.move(to: CGPoint(x: 6 * k, y: 21 * k))
            flanges.addLine(to: CGPoint(x: 18 * k, y: 21 * k))
            context.stroke(flanges, with: .color(Theme.wood), style: StrokeStyle(lineWidth: 2 * k, lineCap: .round))
            let body = Path(roundedRect: CGRect(x: 7.5 * k, y: 5 * k, width: 9 * k, height: 14 * k), cornerRadius: 2.5 * k)
            if full {
                context.fill(body, with: .color(yarn.main))
                var wraps = Path()
                wraps.move(to: CGPoint(x: 8 * k, y: 9 * k))
                wraps.addLine(to: CGPoint(x: 16 * k, y: 11 * k))
                wraps.move(to: CGPoint(x: 8 * k, y: 13 * k))
                wraps.addLine(to: CGPoint(x: 16 * k, y: 15 * k))
                context.stroke(wraps, with: .color(yarn.light), lineWidth: 1.4 * k)
            } else {
                context.stroke(body, with: .color(Theme.dash), lineWidth: 1.8 * k)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Sewing needle with a little thread, used for the hint button.
struct NeedleIcon: View {
    var size: CGFloat = 26

    var body: some View {
        Canvas { context, s in
            let k = s.width / 24
            var shaft = Path()
            shaft.move(to: CGPoint(x: 4 * k, y: 20 * k))
            shaft.addLine(to: CGPoint(x: 18.5 * k, y: 5.5 * k))
            context.stroke(shaft, with: .color(Theme.ink), style: StrokeStyle(lineWidth: 2 * k, lineCap: .round))
            var eye = Path(ellipseIn: CGRect(x: -1.6 * k, y: -2.6 * k, width: 3.2 * k, height: 5.2 * k))
            eye = eye.applying(CGAffineTransform(rotationAngle: .pi / 4))
                .applying(CGAffineTransform(translationX: 19.5 * k, y: 4.5 * k))
            context.stroke(eye, with: .color(Theme.ink), lineWidth: 1.8 * k)
            let thread = SVGPath.make("M4 20c3-1 5 1 8-1s4-5 7-4").applying(CGAffineTransform(scaleX: k, y: k))
            context.stroke(thread, with: .color(Theme.yarn), style: StrokeStyle(lineWidth: 2 * k, lineCap: .round))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

import SwiftUI

/// Minimal SVG path-data reader for the hand-drawn art in this app.
/// Supports M L H V C S Q T Z in absolute and relative form (no arcs).
enum SVGPath {
    static func make(_ d: String) -> Path {
        var path = Path()
        let chars = Array(d)
        var i = 0
        var command: Character = "M"
        var current = CGPoint.zero
        var subpathStart = CGPoint.zero
        var lastCubicControl: CGPoint? = nil
        var lastQuadControl: CGPoint? = nil

        func isDigit(_ c: Character) -> Bool { c >= "0" && c <= "9" }

        func skipSeparators() {
            while i < chars.count, chars[i] == " " || chars[i] == "," || chars[i] == "\n" || chars[i] == "\t" {
                i += 1
            }
        }

        func startsNumber() -> Bool {
            skipSeparators()
            guard i < chars.count else { return false }
            let c = chars[i]
            return isDigit(c) || c == "-" || c == "+" || c == "."
        }

        func number() -> CGFloat {
            skipSeparators()
            var text = ""
            if i < chars.count, chars[i] == "-" || chars[i] == "+" {
                text.append(chars[i])
                i += 1
            }
            var seenDot = false
            while i < chars.count {
                let c = chars[i]
                if isDigit(c) {
                    text.append(c)
                } else if c == "." && !seenDot {
                    seenDot = true
                    text.append(c)
                } else {
                    break
                }
                i += 1
            }
            if text.hasPrefix(".") { text = "0" + text }
            if text.hasPrefix("-.") { text = "-0" + text.dropFirst() }
            return CGFloat(Double(text) ?? 0)
        }

        func point(relative: Bool) -> CGPoint {
            let x = number()
            let y = number()
            return relative ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
        }

        while true {
            skipSeparators()
            guard i < chars.count else { break }
            let c = chars[i]
            if c.isLetter {
                command = c
                i += 1
                if c == "Z" || c == "z" {
                    path.closeSubpath()
                    current = subpathStart
                    lastCubicControl = nil
                    lastQuadControl = nil
                    continue
                }
            } else if !startsNumber() {
                i += 1
                continue
            }
            let relative = command.isLowercase
            switch command {
            case "M", "m":
                current = point(relative: relative)
                subpathStart = current
                path.move(to: current)
                // Further pairs after a moveto are line-tos.
                command = relative ? "l" : "L"
                lastCubicControl = nil
                lastQuadControl = nil
            case "L", "l":
                current = point(relative: relative)
                path.addLine(to: current)
                lastCubicControl = nil
                lastQuadControl = nil
            case "H", "h":
                let x = number()
                current = CGPoint(x: relative ? current.x + x : x, y: current.y)
                path.addLine(to: current)
                lastCubicControl = nil
                lastQuadControl = nil
            case "V", "v":
                let y = number()
                current = CGPoint(x: current.x, y: relative ? current.y + y : y)
                path.addLine(to: current)
                lastCubicControl = nil
                lastQuadControl = nil
            case "C", "c":
                let c1 = point(relative: relative)
                let c2 = point(relative: relative)
                let end = point(relative: relative)
                path.addCurve(to: end, control1: c1, control2: c2)
                lastCubicControl = c2
                lastQuadControl = nil
                current = end
            case "S", "s":
                let c1: CGPoint
                if let last = lastCubicControl {
                    c1 = CGPoint(x: 2 * current.x - last.x, y: 2 * current.y - last.y)
                } else {
                    c1 = current
                }
                let c2 = point(relative: relative)
                let end = point(relative: relative)
                path.addCurve(to: end, control1: c1, control2: c2)
                lastCubicControl = c2
                lastQuadControl = nil
                current = end
            case "Q", "q":
                let c1 = point(relative: relative)
                let end = point(relative: relative)
                path.addQuadCurve(to: end, control: c1)
                lastQuadControl = c1
                lastCubicControl = nil
                current = end
            case "T", "t":
                let c1: CGPoint
                if let last = lastQuadControl {
                    c1 = CGPoint(x: 2 * current.x - last.x, y: 2 * current.y - last.y)
                } else {
                    c1 = current
                }
                let end = point(relative: relative)
                path.addQuadCurve(to: end, control: c1)
                lastQuadControl = c1
                lastCubicControl = nil
                current = end
            default:
                // Unsupported command (arcs): skip its numbers.
                while startsNumber() { _ = number() }
            }
        }
        return path
    }
}

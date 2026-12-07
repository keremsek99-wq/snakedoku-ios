import SwiftUI

/// Purl's yarn colours. Terracotta from the start; finishing chapter N earns one more.
struct Yarn: Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    let mainHex: UInt32
    let darkHex: UInt32
    let lightHex: UInt32
    /// 0 = owned from the start; N = earned by finishing chapter N.
    let chapter: Int

    /// In the interface language; `name` is the English key.
    var displayName: String { name.localized }

    var main: Color { Color(hex: mainHex) }
    var dark: Color { Color(hex: darkHex) }
    var light: Color { Color(hex: lightHex) }

    static let terracotta = Yarn(id: "terracotta", name: "Terracotta", mainHex: 0xC8553D, darkHex: 0x9C3E2B, lightHex: 0xE58A6E, chapter: 0)

    static let all: [Yarn] = [
        terracotta,
        Yarn(id: "sage", name: "Kitchen sage", mainHex: 0x7E9F7A, darkHex: 0x5F7D5B, lightHex: 0xA9C3A5, chapter: 1),
        Yarn(id: "seaglass", name: "Sea glass", mainHex: 0x4E9CB8, darkHex: 0x2F6F8F, lightHex: 0x8CC3D6, chapter: 2),
        Yarn(id: "harbour", name: "Harbour teal", mainHex: 0x3E8A86, darkHex: 0x2B6662, lightHex: 0x7CB8B4, chapter: 3),
        Yarn(id: "frost", name: "Frost", mainHex: 0x8FA9C9, darkHex: 0x5B7DB1, lightHex: 0xC7D6E8, chapter: 4),
        Yarn(id: "cinnamon", name: "Cinnamon", mainHex: 0xB5835A, darkHex: 0x8C5A3C, lightHex: 0xD4AA82, chapter: 5),
        Yarn(id: "rose", name: "Wedding rose", mainHex: 0xC46A7E, darkHex: 0x9A4B5E, lightHex: 0xE39AAB, chapter: 6),
        Yarn(id: "plum", name: "Plum", mainHex: 0x8C6BA8, darkHex: 0x664C80, lightHex: 0xB59ACB, chapter: 7),
        Yarn(id: "olive", name: "Olive", mainHex: 0x8A8F3C, darkHex: 0x666A2A, lightHex: 0xB4B86E, chapter: 8),
        Yarn(id: "lullaby", name: "Lullaby", mainHex: 0xE8A0A0, darkHex: 0xC07474, lightHex: 0xF4C7C7, chapter: 9),
        Yarn(id: "midnight", name: "Midnight", mainHex: 0x3D405B, darkHex: 0x2A2C40, lightHex: 0x6E7194, chapter: 10),
    ]

    static func find(_ id: String) -> Yarn {
        all.first { $0.id == id } ?? terracotta
    }

    /// The yarn earned by finishing this chapter, if any.
    static func earned(by chapter: Int) -> Yarn? {
        all.first { $0.chapter == chapter && chapter > 0 }
    }

    /// Owned once the chapter's last level has been solved.
    func isOwned(nextLevel: Int) -> Bool {
        chapter == 0 || nextLevel > Chapter(number: chapter).lastLevel
    }
}

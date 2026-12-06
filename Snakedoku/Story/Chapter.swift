import SwiftUI

/// 24 levels make one chapter quilt. Chapters 1–10 tell Nine's story; after that
/// the quilts are seasonal.
struct Chapter: Equatable, Hashable, Identifiable {
    static let size = 24

    let number: Int

    var id: Int { number }

    init(number: Int) {
        self.number = max(1, number)
    }

    init(level: Int) {
        number = (max(1, level) - 1) / Chapter.size + 1
    }

    var firstLevel: Int { (number - 1) * Chapter.size + 1 }
    var lastLevel: Int { number * Chapter.size }
    var levels: ClosedRange<Int> { firstLevel...lastLevel }

    /// 0-based slot of a level inside its chapter quilt.
    static func slot(of level: Int) -> Int {
        (max(1, level) - 1) % size
    }

    static func isLastPatch(_ level: Int) -> Bool {
        slot(of: level) == size - 1
    }

    static let story = [
        "Nine's kitchen",
        "Summer by the sea",
        "Grandpa's boat",
        "First snow",
        "Auntie's bakery",
        "The wedding",
        "Moving away",
        "Postcards from afar",
        "A new baby",
        "Coming home",
    ]

    /// In the interface language; `story` holds the English keys.
    var title: String {
        if number <= Chapter.story.count { return Chapter.story[number - 1].localized }
        let extra = number - Chapter.story.count - 1
        let round = extra / 4 + 1
        switch extra % 4 {
        case 0: return String(localized: "Winter quilt \(round)")
        case 1: return String(localized: "Spring quilt \(round)")
        case 2: return String(localized: "Summer quilt \(round)")
        default: return String(localized: "Autumn quilt \(round)")
        }
    }

    var next: Chapter { Chapter(number: number + 1) }

    /// Fabric colours for this chapter's patches.
    var palette: [Color] {
        Chapter.palettes[(number - 1) % Chapter.palettes.count].map { Color(hex: $0) }
    }

    static let palettes: [[UInt32]] = [
        [0xC8553D, 0xD9A441, 0x7E9F7A, 0x2F4B7C, 0xD98C8C, 0xB5835A], // kitchen
        [0x2F6F8F, 0x4E9CB8, 0xE2B04A, 0xE07A5F, 0x7FB3A6, 0x3D5A80], // sea
        [0x1F4E79, 0xC8553D, 0xE9C46A, 0x6B8F71, 0x8C6BA8, 0x4A90A4], // boat
        [0x5B7DB1, 0x8FA9C9, 0xC8553D, 0x2F4B7C, 0x9DB4A0, 0xB07BAC], // snow
        [0xD9A441, 0xB5835A, 0xC8553D, 0xE8C07D, 0x8C5A3C, 0x7E9F7A], // bakery
        [0xD98C8C, 0xC46A7E, 0xE9C46A, 0x7E9F7A, 0x8C6BA8, 0xE89F8C], // wedding
        [0x6E7F99, 0x8C6BA8, 0xB5835A, 0x5F7D5B, 0xC8553D, 0x3D5A80], // moving
        [0xE07A5F, 0x3D405B, 0x81B29A, 0xE2B04A, 0x2F6F8F, 0xC46A7E], // postcards
        [0x7FA7C9, 0xE8A0A0, 0x9BC1BC, 0xD9A441, 0x8C6BA8, 0x81B29A], // baby
        [0xC8553D, 0x2F4B7C, 0xD9A441, 0x7E9F7A, 0x8C6BA8, 0x3E8A86], // home
    ]
}

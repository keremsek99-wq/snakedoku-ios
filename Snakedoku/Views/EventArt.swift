#if DEBUG
import SwiftUI

/// Text-free artwork for the App Store In-App Event (CI only: `-screen eventArt -eventLayout card|details`).
/// The card is landscape, so it is drawn turned 90° and the portrait simulator screenshot is turned back
/// and cropped to 1920 × 1080 afterwards. The details image is cropped to 1080 × 1920.
struct EventArtView: View {
    let landscape: Bool

    var body: some View {
        Canvas { c, size in
            if landscape {
                var g = c
                g.translateBy(x: size.width, y: 0)
                g.rotate(by: .degrees(90))
                EventArt.draw(g, CGSize(width: size.height, height: size.width))
            } else {
                EventArt.draw(c, size)
            }
        }
        .ignoresSafeArea()
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
    }
}

enum EventArt {
    static func draw(_ c: GraphicsContext, _ size: CGSize) {
        let landscape = size.width > size.height
        quilt(c, size)
        // The part that survives the crop to 16:9 or 9:16.
        let ratio: CGFloat = landscape ? 16.0 / 9.0 : 9.0 / 16.0
        var safe = CGRect(origin: .zero, size: size)
        if size.width / size.height > ratio {
            let w = size.height * ratio
            safe = CGRect(x: (size.width - w) / 2, y: 0, width: w, height: size.height)
        } else {
            let h = size.width / ratio
            safe = CGRect(x: 0, y: (size.height - h) / 2, width: size.width, height: h)
        }
        let moon = SewingBox.find("needle.moon")
        let crown = SewingBox.find("kitten.crown")
        if landscape {
            // The App Store puts a round button in the top-right corner and the title over the
            // bottom third, so Purl's head sits right of centre and everything stays above 62 %.
            let k = safe.height * 0.55 / 300
            sewingBox(Art.place(c, safe.minX + safe.width * 0.06, safe.minY + safe.height * 0.06, k))
            let s = k * 1.15
            Art.purl(Art.place(c, safe.minX + safe.width * 0.80 - 180 * s, safe.minY + safe.height * 0.30 - 46 * s, s),
                     needle: moon)
            let kk = k * 0.85
            Art.kitten(Art.place(c, safe.minX + safe.width * 0.70, safe.minY + safe.height * 0.62 - 160 * kk, kk),
                       withYarn: true, accessory: crown)
        } else {
            // The details page blurs the lower half under the text: Purl climbs out of the box and
            // Düğüm sits on the lid, all above 52 %.
            let s = safe.width * 0.84 / 400 * 1.1
            Art.purl(Art.place(c, safe.minX + safe.width * 0.20, safe.minY + safe.height * 0.04, s), needle: moon)
            let k = safe.width * 0.72 / 400
            let boxTop = safe.minY + safe.height * 0.22
            sewingBox(Art.place(c, safe.minX + (safe.width - 400 * k) / 2, boxTop, k))
            let kk = safe.width * 0.21 / 170
            Art.kitten(Art.place(c, safe.minX + safe.width * 0.68, boxTop + 6 * k - 160 * kk, kk),
                       withYarn: false, accessory: crown)
        }
    }

    /// A soft background quilt with a patch from every chapter's fabric.
    private static func quilt(_ c: GraphicsContext, _ size: CGSize) {
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.linen))
        let cell = max(size.width, size.height) / 9
        let cols = Int(size.width / cell) + 2
        let rows = Int(size.height / cell) + 2
        for r in 0..<rows {
            for col in 0..<cols {
                let n = r * 7 + col * 3
                let palette = Chapter(number: n % 10 + 1).palette
                let rect = CGRect(x: CGFloat(col) * cell - cell / 2, y: CGFloat(r) * cell - cell / 2,
                                  width: cell - 6, height: cell - 6)
                var patch = c
                patch.opacity = 0.5
                patch.fill(Path(roundedRect: rect, cornerRadius: 8), with: .color(palette[(r + col) % palette.count]))
                c.stroke(Path(roundedRect: rect.insetBy(dx: 5, dy: 5), cornerRadius: 5),
                         with: .color(Theme.linen.opacity(0.85)), style: StrokeStyle(lineWidth: 2, dash: [7, 6]))
            }
        }
    }

    /// Nine's open sewing box with every kind of piece, in a 400 × 300 box.
    private static func sewingBox(_ c: GraphicsContext) {
        let wood = Color(hex: 0xA97452)
        // Open lid lined with rose fabric, a pincushion with two needles.
        c.fill(Path(roundedRect: CGRect(x: 30, y: 6, width: 340, height: 124), cornerRadius: 16), with: .color(Color(hex: 0xC08A5E)))
        c.fill(Path(roundedRect: CGRect(x: 44, y: 18, width: 312, height: 104), cornerRadius: 10), with: .color(Color(hex: 0xE8A0A0)))
        for y in stride(from: 32.0, through: 110, by: 20) {
            for x in stride(from: 60.0, through: 240, by: 24) {
                Art.circle(c, CGFloat(x), CGFloat(y), 2.2, Color(hex: 0xF6D0D0))
            }
        }
        Art.needle(c, from: CGPoint(x: 296, y: 72), to: CGPoint(x: 330, y: 28), width: 3.5, item: SewingBox.find("needle.silver"))
        Art.needle(c, from: CGPoint(x: 290, y: 74), to: CGPoint(x: 262, y: 30), width: 3.5, item: SewingBox.find("needle.redbead"))
        Art.ellipse(c, 294, 80, 34, 26, Theme.rose)
        Art.stroke(c, "M294 56v48M264 80h60", Color(hex: 0xB65A60), 2)
        // Tray with three compartments.
        c.fill(Path(roundedRect: CGRect(x: 10, y: 120, width: 380, height: 176), cornerRadius: 18), with: .color(wood))
        c.fill(Path(roundedRect: CGRect(x: 24, y: 134, width: 352, height: 130), cornerRadius: 10), with: .color(Color(hex: 0xF3E1C6)))
        Art.stroke(c, "M142 134v130M258 134v130", wood, 6)
        // Thimbles.
        for (i, item) in SewingBox.items(in: .thimble).enumerated() {
            let row = i / 3
            let col = i % 3
            let x = row == 0 ? 52 + CGFloat(col) * 31 : 67 + CGFloat(col) * 31
            SewingIcon.thimble(c, center: CGPoint(x: x, y: 176 + CGFloat(row) * 54), item: item)
        }
        // Button sets.
        for (i, item) in SewingBox.items(in: .buttons).dropFirst().prefix(9).enumerated() {
            let p = CGPoint(x: 164 + CGFloat(i % 3) * 36, y: 162 + CGFloat(i / 3) * 36)
            SewingIcon.button(c, center: p, radius: 14, item: item, number: nil)
        }
        // Needles.
        for (i, item) in SewingBox.items(in: .needle).enumerated() {
            let x = 274 + CGFloat(i) * 13
            Art.needle(c, from: CGPoint(x: x, y: 254), to: CGPoint(x: x + 14, y: 146), width: 4, item: item)
        }
        // Front lip with a brass clasp.
        c.fill(Path(roundedRect: CGRect(x: 10, y: 262, width: 380, height: 34), cornerRadius: 12), with: .color(Color(hex: 0x8C5A3C)))
        Art.circle(c, 200, 270, 9, Theme.button)
        Art.circle(c, 200, 270, 3.5, Theme.buttonDark)
    }
}
#endif

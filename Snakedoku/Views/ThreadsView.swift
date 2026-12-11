import SwiftUI

/// Nine's sewing box (1.2): Purl's yarns, needles, button sets, thimbles and Düğüm's things.
/// Kept under the old route name (.threads) so links and CI shots stay valid.
struct ThreadsView: View {
    @EnvironmentObject private var progress: ProgressStore
    @Environment(\.dismiss) private var dismiss
    @State private var tab: SewingTab

    init(tab: SewingTab = SewingTab.debugInitial ?? .threads) {
        _tab = State(initialValue: tab)
    }

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                HStack {
                    TopBarButton(symbol: "chevron.left", label: "Back") { dismiss() }
                    Spacer()
                    Text("Sewing box")
                        .font(Theme.title(26))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Group {
                        if tab == .pins {
                            Text("\(pinCount)/\(Badges.all.count)")
                                .accessibilityLabel(Text("\(pinCount) of \(Badges.all.count) pins"))
                        } else {
                            Text("\(ownedCount)/\(SewingBox.all.count)")
                                .accessibilityLabel(Text("\(ownedCount) of \(SewingBox.all.count) pieces"))
                        }
                    }
                    .font(Theme.ui(14, .heavy))
                    .foregroundStyle(Theme.quiet)
                    .lineLimit(1)
                    .fixedSize()
                    .frame(minWidth: 44, minHeight: 44)
                }
                .padding(.top, 8)

                tabs.padding(.top, 10)
                preview
                    .frame(height: 150)
                    .padding(.top, 16)
                Text(previewTitle)
                    .font(Theme.ui(17, .heavy))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 6)
                Text(subtitle)
                    .font(Theme.ui(14, .regular))
                    .foregroundStyle(Theme.quiet)
                    .multilineTextAlignment(.center)
                    .padding(.top, 2)

                LazyVGrid(columns: columns, spacing: 12) {
                    if tab == .pins {
                        let stats = Badges.stats(from: progress.data)
                        ForEach(Badges.all) { badge in
                            BadgeCell(badge: badge, earned: progress.hasBadge(badge.id), stats: stats)
                        }
                    } else if let slot = tab.slot {
                        ForEach(SewingBox.shown(in: slot)) { item in cell(item) }
                    } else {
                        ForEach(Yarn.all) { yarn in cell(yarn) }
                    }
                }
                .padding(.top, 22)
                if tab == .pins {
                    Button {
                        GameCenter.shared.showAchievements()
                    } label: {
                        Label("See pins in Game Center", systemImage: "gamecontroller")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .padding(.top, 20)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 30)
        }
        .background(Theme.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            Track.collectionOpened(tab: tab.rawValue, owned: tab == .pins ? pinCount : ownedCount)
            progress.markSewingSeen()
            if tab == .pins { progress.markBadgesSeen() }
        }
        .onChange(of: tab) { _, now in
            if now == .pins {
                Track.collectionOpened(tab: now.rawValue, owned: pinCount)
                progress.markBadgesSeen()
            }
        }
    }

    private var ownedCount: Int { SewingBox.all.filter { progress.owns($0) }.count }
    private var pinCount: Int { progress.data.badges.count }

    private var subtitle: LocalizedStringKey {
        switch tab {
        case .threads: return "Finish a chapter quilt to earn a new yarn."
        case .pins: return "Earn pins by playing. Secret pins stay wrapped until you find them."
        default: return "Earn pieces by playing. Tap one to wear it."
        }
    }

    // MARK: Tabs

    private var tabs: some View {
        ScrollViewReader { reader in
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SewingTab.allCases) { t in
                    Button {
                        Haptics.step()
                        tab = t
                        withAnimation(.easeInOut(duration: 0.25)) { reader.scrollTo(t, anchor: .center) }
                    } label: {
                        HStack(spacing: 5) {
                            Text(t.title)
                            if t == .pins && tab != .pins && !progress.unseenBadges.isEmpty {
                                Circle().fill(Theme.rose).frame(width: 7, height: 7)
                            }
                        }
                            .font(Theme.ui(14, .heavy))
                            .lineLimit(1)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .foregroundStyle(tab == t ? Color.white : Theme.ink)
                            .background(tab == t ? Theme.sewn : Theme.card, in: Capsule())
                            .overlay(Capsule().stroke(tab == t ? Color.clear : Theme.grid, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(tab == t ? .isSelected : [])
                    .id(t)
                }
            }
            .padding(.leading, 2)
            .padding(.trailing, 30)
        }
        // The right edge fades so the row reads as "more to the right" (1.3).
        .mask(
            HStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 30)
            }
        )
        // A tab opened from a deep link may sit past the right edge.
        .onAppear { reader.scrollTo(tab, anchor: .center) }
        }
    }

    @ViewBuilder
    private var preview: some View {
        switch tab {
        case .threads, .needles:
            ArtView.purl(yarn: progress.yarn, needle: progress.equipped(.needle))
        case .buttons:
            ButtonRowPreview(item: progress.equipped(.buttons))
        case .thimbles:
            ThimbleShelf(owned: { progress.owns($0) })
        case .kitten:
            ArtView.kitten(asleep: false, withYarn: true, accessory: progress.equipped(.kitten))
        case .pins:
            PincushionView(earned: progress.data.badges)
        }
    }

    private var previewTitle: String {
        switch tab {
        case .threads: return progress.yarn.displayName
        case .pins:
            return String(localized: "\(pinCount) of \(Badges.all.count) pins")
        case .thimbles:
            let n = SewingBox.items(in: .thimble).filter { progress.owns($0) }.count
            return String(localized: "\(n) of \(SewingBox.items(in: .thimble).count) pieces")
        case .needles, .buttons, .kitten:
            return progress.equipped(tab.slot!)?.displayName ?? "Düğüm"
        }
    }

    // MARK: Cells

    private func cell(_ item: SewingItem) -> some View {
        let owned = progress.owns(item)
        let worn = item.slot.isWearable && progress.equipped(item.slot) == item
        return Button {
            guard owned, item.slot.isWearable else { return }
            Haptics.step()
            if worn && item.slot == .kitten {
                progress.equip(nil, in: .kitten)
            } else if !worn {
                progress.equip(item, in: item.slot)
                Track.collectionEquipped(item.id)
            }
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    SewingIcon(item: item)
                        .frame(width: 54, height: 54)
                        .opacity(owned ? 1 : 0.3)
                    if !owned {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Theme.quiet)
                    }
                }
                Text(item.displayName)
                    .font(Theme.ui(13, .bold))
                    .foregroundStyle(owned ? Theme.ink : Theme.quiet)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
                    .frame(height: 34)
                Text(status(item, owned: owned, worn: worn))
                    .font(Theme.ui(11, .heavy))
                    .foregroundStyle(worn ? Theme.sewn : Theme.quiet)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .padding(.horizontal, 6)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(worn ? item.accent : Theme.grid, lineWidth: worn ? 3 : 2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(item.displayName), \(status(item, owned: owned, worn: worn))")
    }

    private func status(_ item: SewingItem, owned: Bool, worn: Bool) -> String {
        if worn { return String(localized: "Worn") }
        if owned { return String(localized: "Owned") }
        let condition = item.rule.condition
        guard let (have, need) = item.rule.progress(SewingBox.stats(from: progress.data)), need > 1 else { return condition }
        return "\(condition) · \(have)/\(need)"
    }

    private func cell(_ yarn: Yarn) -> some View {
        let owned = yarn.isOwned(nextLevel: progress.data.level)
        let chosen = progress.yarn == yarn
        return Button {
            guard owned else { return }
            Haptics.step()
            progress.chooseYarn(yarn)
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    SpoolIcon(full: true, size: 54, yarn: yarn)
                        .opacity(owned ? 1 : 0.35)
                    if !owned {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Theme.quiet)
                    }
                }
                Text(yarn.displayName)
                    .font(Theme.ui(13, .bold))
                    .foregroundStyle(owned ? Theme.ink : Theme.quiet)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(status(owned: owned, chosen: chosen, yarn: yarn))
                    .font(Theme.ui(11, .heavy))
                    .foregroundStyle(chosen ? Theme.sewn : Theme.quiet)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(chosen ? yarn.main : Theme.grid, lineWidth: chosen ? 3 : 2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibility(owned: owned, chosen: chosen, yarn: yarn))
    }

    private func status(owned: Bool, chosen: Bool, yarn: Yarn) -> String {
        if !owned { return String(localized: "Chapter \(yarn.chapter)") }
        return chosen ? String(localized: "On Purl") : String(localized: "Owned")
    }

    private func accessibility(owned: Bool, chosen: Bool, yarn: Yarn) -> String {
        if !owned { return String(localized: "\(yarn.displayName), earned by finishing chapter \(yarn.chapter)") }
        return chosen ? String(localized: "\(yarn.displayName), on Purl") : yarn.displayName
    }
}

enum SewingTab: String, CaseIterable, Identifiable {
    case threads, needles, buttons, thimbles, kitten, pins
    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .threads: return "Threads"
        case .needles: return "Needles"
        case .buttons: return "Buttons"
        case .thimbles: return "Thimbles"
        case .kitten: return "Düğüm"
        case .pins: return "Pins"
        }
    }

    var slot: SewingSlot? {
        switch self {
        case .threads: return nil
        case .needles: return .needle
        case .buttons: return .buttons
        case .thimbles: return .thimble
        case .kitten: return .kitten
        case .pins: return nil
        }
    }

    /// CI screenshots: -sewingTab needles
    static var debugInitial: SewingTab? {
        #if DEBUG
        return UserDefaults.standard.string(forKey: "sewingTab").flatMap(SewingTab.init(rawValue:))
        #else
        return nil
        #endif
    }
}

extension SewingRule {
    /// What the player has to do, in the interface language.
    var condition: String {
        switch self {
        case .start: return String(localized: "From the start")
        case .chapter(let n): return String(localized: "Finish chapter \(n)")
        case .levels(let n): return String(localized: "Stitch \(n) levels")
        case .noNeedle(let n): return String(localized: "\(n) levels without a needle")
        case .streak(let n): return String(localized: "\(n)-day streak")
        case .dailies(let n): return n == 1 ? String(localized: "First daily patch") : String(localized: "\(n) daily patches")
        case .dailiesInMonth(let n): return String(localized: "\(n) daily patches in one month")
        case .fullMonth: return String(localized: "Every daily patch of a month")
        case .firstTangle: return String(localized: "Get tangled once")
        case .secretPins: return String(localized: "Find every secret pin")
        }
    }
}

/// One sewing box item as a small picture.
struct SewingIcon: View {
    let item: SewingItem

    var body: some View {
        Canvas { c, size in
            let ctx = Art.fit(c, box: CGSize(width: 60, height: 60), in: size)
            switch item.slot {
            case .needle:
                Art.needle(ctx, from: CGPoint(x: 14, y: 50), to: CGPoint(x: 44, y: 14), width: 4, item: item)
            case .buttons:
                SewingIcon.button(ctx, center: CGPoint(x: 30, y: 30), radius: 20, item: item, number: nil)
            case .thimble:
                SewingIcon.thimble(ctx, center: CGPoint(x: 30, y: 34), item: item)
            case .kitten:
                Art.circle(ctx, 30, 30, 26, Theme.kitten.opacity(0.35))
                Art.kittenAccessory(ctx, item, neck: CGPoint(x: 30, y: 32), crown: CGPoint(x: 30, y: 40), scale: 1.1)
            }
        }
        .accessibilityHidden(true)
    }

    static func button(_ c: GraphicsContext, center p: CGPoint, radius r: CGFloat, item: SewingItem?, number: Int?) {
        let disc = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
        c.fill(disc, with: .color(item?.main ?? Theme.button))
        c.stroke(disc, with: .color(item?.accent ?? Theme.buttonDark), lineWidth: r * 0.14)
        if let number {
            let label = Text("\(number)")
                .font(.system(size: r, weight: .heavy, design: .rounded))
                .foregroundColor(Art.buttonInk(for: item))
            c.draw(label, at: p)
        } else {
            for (dx, dy) in [(-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0), (1.0, 1.0)] {
                Art.circle(c, p.x + CGFloat(dx) * r * 0.28, p.y + CGFloat(dy) * r * 0.28, r * 0.12, item?.accent ?? Theme.buttonDark)
            }
        }
    }

    static func thimble(_ c: GraphicsContext, center p: CGPoint, item: SewingItem) {
        var body = Path()
        body.move(to: CGPoint(x: p.x - 15, y: p.y + 16))
        body.addLine(to: CGPoint(x: p.x - 13, y: p.y - 8))
        body.addQuadCurve(to: CGPoint(x: p.x + 13, y: p.y - 8), control: CGPoint(x: p.x, y: p.y - 24))
        body.addLine(to: CGPoint(x: p.x + 15, y: p.y + 16))
        body.closeSubpath()
        c.fill(body, with: .color(item.main))
        c.stroke(body, with: .color(item.accent), lineWidth: 2)
        for row in 0..<3 {
            for col in -2...2 {
                Art.circle(c, p.x + CGFloat(col) * 5, p.y - 6 + CGFloat(row) * 6, 1.1, item.accent.opacity(0.7))
            }
        }
        c.fill(Path(roundedRect: CGRect(x: p.x - 16, y: p.y + 12, width: 32, height: 6), cornerRadius: 3), with: .color(item.accent))
        if item.id == "thimble.flower" {
            Art.circle(c, p.x, p.y + 2, 4, Theme.rose)
            Art.circle(c, p.x, p.y + 2, 1.6, .white)
        }
    }
}

/// Five board buttons in the worn set, for the Buttons tab.
private struct ButtonRowPreview: View {
    let item: SewingItem?

    var body: some View {
        Canvas { c, size in
            let ctx = Art.fit(c, box: CGSize(width: 260, height: 90), in: size)
            var line = Path()
            line.move(to: CGPoint(x: 26, y: 45))
            line.addLine(to: CGPoint(x: 234, y: 45))
            ctx.stroke(line, with: .color(Theme.dash), style: StrokeStyle(lineWidth: 3, dash: [6, 6]))
            for i in 0..<5 {
                SewingIcon.button(ctx, center: CGPoint(x: 26 + CGFloat(i) * 52, y: 45), radius: 20, item: item, number: i + 1)
            }
        }
        .aspectRatio(260.0 / 90.0, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Every thimble on a shelf; the ones not yet earned are faded.
private struct ThimbleShelf: View {
    let owned: (SewingItem) -> Bool

    var body: some View {
        Canvas { c, size in
            let ctx = Art.fit(c, box: CGSize(width: 300, height: 100), in: size)
            ctx.fill(Path(roundedRect: CGRect(x: 8, y: 74, width: 284, height: 10), cornerRadius: 4), with: .color(Color(hex: 0xC79A6B)))
            for (i, item) in SewingBox.items(in: .thimble).enumerated() {
                var layer = ctx
                layer.opacity = owned(item) ? 1 : 0.25
                SewingIcon.thimble(layer, center: CGPoint(x: 38 + CGFloat(i) * 56, y: 56), item: item)
            }
        }
        .aspectRatio(3, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Daily patches of one month laid out like a calendar.
struct MonthQuiltView: View {
    let month: MonthQuilt
    let results: [String: DailyResult]
    let todayKey: String
    var cell: CGFloat = 34
    var gap: CGFloat = 4
    /// Owned thimbles, lined up on the quilt's corner (1.2).
    var thimbles: [SewingItem] = []
    /// Opens a missed day's puzzle (album only, 1.3). Nil keeps the quilt a picture.
    var onOpen: ((String) -> Void)? = nil

    private let letters = AppLocale.weekdayLetters()

    var body: some View {
        let blanks = month.leadingBlanks()
        let days = month.dayCount()
        let rows = (blanks + days + 6) / 7
        VStack(spacing: gap) {
            HStack(spacing: gap) {
                ForEach(0..<7, id: \.self) { i in
                    Text(letters[i])
                        .font(Theme.ui(max(9, cell * 0.3), .heavy))
                        .foregroundStyle(Theme.quiet)
                        .frame(width: cell)
                }
            }
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: gap) {
                    ForEach(0..<7, id: \.self) { col in
                        slot(day: row * 7 + col - blanks + 1, days: days)
                    }
                }
            }
        }
        .padding(cell * 0.25)
        .background(Theme.linenDeep, in: RoundedRectangle(cornerRadius: cell * 0.3, style: .continuous))
        .overlay(alignment: .bottomTrailing) {
            if !thimbles.isEmpty {
                HStack(spacing: -cell * 0.12) {
                    ForEach(thimbles) { item in
                        SewingIcon(item: item).frame(width: cell * 0.62, height: cell * 0.62)
                    }
                }
                .offset(x: cell * 0.18, y: cell * 0.34)
            }
        }
        .accessibilityElement(children: onOpen == nil ? .ignore : .contain)
        .accessibilityLabel("\(month.title()) quilt, \(month.stitched(in: results)) days stitched")
    }

    /// A past day with a puzzle in the pack that hasn't been stitched yet.
    private func canOpen(_ key: String) -> Bool {
        onOpen != nil && key < todayKey && results[key] == nil && PackStore.shared.daily(forKey: key) != nil
    }

    @ViewBuilder
    private func slot(day: Int, days: Int) -> some View {
        if day < 1 || day > days {
            Color.clear.frame(width: cell, height: cell)
        } else {
            let key = month.key(day: day)
            if results[key] != nil, let design = PatchDesign.forDay(key) {
                PatchView(design: design)
                    .frame(width: cell, height: cell)
                    .clipShape(RoundedRectangle(cornerRadius: cell * 0.12, style: .continuous))
            } else if canOpen(key), let onOpen {
                Button { onOpen(key) } label: {
                    RoundedRectangle(cornerRadius: cell * 0.12, style: .continuous)
                        .fill(Theme.card)
                        .overlay(
                            RoundedRectangle(cornerRadius: cell * 0.12, style: .continuous)
                                .stroke(Theme.hole, style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
                        )
                        .overlay(
                            Text("\(day)")
                                .font(Theme.ui(max(8, cell * 0.3), .bold))
                                .foregroundStyle(Theme.quiet)
                        )
                        .frame(width: cell, height: cell)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Stitch \(PackStore.displayDay(key))"))
            } else {
                RoundedRectangle(cornerRadius: cell * 0.12, style: .continuous)
                    .fill(key == todayKey ? Theme.blush : Theme.linen)
                    .overlay(
                        RoundedRectangle(cornerRadius: cell * 0.12, style: .continuous)
                            .stroke(key == todayKey ? Theme.yarn : Theme.dash,
                                    style: StrokeStyle(lineWidth: key == todayKey ? 2 : 1, dash: [4, 3]))
                    )
                    .overlay(
                        Text("\(day)")
                            .font(Theme.ui(max(8, cell * 0.3), .bold))
                            .foregroundStyle(key < todayKey ? Theme.dash : (key == todayKey ? Theme.yarnDark : Theme.quiet.opacity(0.6)))
                    )
                    .frame(width: cell, height: cell)
            }
        }
    }
}

/// Share picture for a month of daily patches.
struct MonthShareCard: View {
    let month: MonthQuilt
    let results: [String: DailyResult]
    let todayKey: String

    var body: some View {
        VStack(spacing: 12) {
            Text("Purl")
                .font(Theme.title(34))
                .foregroundStyle(Theme.yarnDark)
            Text(String(localized: "\(month.title()) · \(month.stitched(in: results)) daily patches").kicker)
                .font(Theme.ui(13, .heavy))
                .tracking(1.3)
                .foregroundStyle(Theme.quiet)
            MonthQuiltView(month: month, results: results, todayKey: todayKey, cell: 40, gap: 5)
            Text("One thread. Every hole. Buttons in order.")
                .font(Theme.ui(13, .regular))
                .foregroundStyle(Theme.quiet)
        }
        .padding(28)
        .background(Theme.paper)
    }
}

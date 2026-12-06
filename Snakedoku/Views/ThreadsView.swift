import SwiftUI

/// The thread box: Purl's yarn colours. One more for every finished chapter.
struct ThreadsView: View {
    @EnvironmentObject private var progress: ProgressStore
    @Environment(\.dismiss) private var dismiss

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                HStack {
                    TopBarButton(symbol: "chevron.left", label: "Back") { dismiss() }
                    Spacer()
                    Text("Threads")
                        .font(Theme.title(26))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }
                .padding(.top, 8)

                ArtView.purl(yarn: progress.yarn)
                    .frame(height: 150)
                    .padding(.top, 18)
                Text(progress.yarn.displayName)
                    .font(Theme.ui(17, .heavy))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 6)
                Text("Finish a chapter quilt to earn a new yarn.")
                    .font(Theme.ui(14, .regular))
                    .foregroundStyle(Theme.quiet)
                    .padding(.top, 2)

                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(Yarn.all) { yarn in
                        cell(yarn)
                    }
                }
                .padding(.top, 22)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 30)
        }
        .background(Theme.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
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

/// Daily patches of one month laid out like a calendar.
struct MonthQuiltView: View {
    let month: MonthQuilt
    let results: [String: DailyResult]
    let todayKey: String
    var cell: CGFloat = 34
    var gap: CGFloat = 4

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
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(month.title()) quilt, \(month.stitched(in: results)) days stitched")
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

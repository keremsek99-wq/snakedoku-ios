import SwiftUI

/// The one-time purchase that turns off ads between levels and opens needle boxes for free.
struct NoAdsView: View {
    /// Where the player came from, for the purchase funnel: patch, offer, settings.
    var source = "settings"
    @ObservedObject var store = Store.shared
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                TopBarButton(symbol: "xmark", label: "Close") { dismiss() }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)

            ZStack(alignment: .bottomTrailing) {
                ArtView.nine()
                    .frame(width: 150, height: 150)
                ArtView.purlHappy()
                    .frame(width: 110, height: 82)
                    .offset(x: 70, y: 8)
            }
            .padding(.top, 8)

            Text("Stitch without interruptions")
                .font(Theme.title(30))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .padding(.top, 18)
                .padding(.horizontal, 24)

            VStack(alignment: .leading, spacing: 14) {
                point("xmark.rectangle", "No ads between levels, ever.")
                point("gift", "Needle boxes open without an ad, three a day.")
                point("person.crop.circle.badge.checkmark", "Buy once. It stays with your Apple ID on all your devices.")
            }
            .padding(.horizontal, 32)
            .padding(.top, 24)

            Spacer(minLength: 16)

            if store.noAds {
                Label("Ads are off. Thank you for supporting Purl.", systemImage: "checkmark.seal.fill")
                    .font(Theme.ui(16, .heavy))
                    .foregroundStyle(Theme.sewn)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            } else {
                // While the product loads the button spins; if loading failed, the hint below
                // says why and the same button asks the App Store again.
                Button {
                    Task { await store.buy() }
                } label: {
                    if store.busy || store.isLoading(store.noAdsLoad) {
                        ProgressView().tint(.white)
                    } else {
                        Text(store.removeAdsTitle)
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(store.busy || store.isLoading(store.noAdsLoad))
                .accessibilityLabel(Text(store.removeAdsTitle))
                .padding(.horizontal, 24)
            }

            Button("Restore purchase") {
                Task { await store.restore() }
            }
            .font(Theme.ui(15, .bold))
            .foregroundStyle(Theme.quiet)
            .disabled(store.busy)
            .padding(.top, 14)

            if let message = store.message ?? (store.noAds ? nil : store.noAdsHint) {
                Text(message)
                    .font(Theme.ui(14, .regular))
                    .foregroundStyle(Theme.quiet)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
            }

            Text("One-time purchase. Payment is charged to your Apple ID.")
                .font(Theme.ui(12, .regular))
                .foregroundStyle(Theme.quiet.opacity(0.8))
                .padding(.top, 12)
            HStack(spacing: 16) {
                Link("Privacy policy", destination: AppLinks.privacy)
                Link("Terms of use", destination: AppLinks.terms)
            }
            .font(Theme.ui(12, .bold))
            .foregroundStyle(Theme.quiet)
            .padding(.top, 6)
            .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity)
        .background(Theme.paper.ignoresSafeArea())
        .task { await store.refresh() }
        .onAppear { Track.offerShown("noads", source: source) }
    }

    private func point(_ symbol: String, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.yarn)
                .frame(width: 26)
            Text(text)
                .font(Theme.ui(16, .regular))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The three needle packs side by side (1.3). Consumable purchases from Store.
struct NeedlePacksRow: View {
    /// Called once a pack's needles are in the box, with how many arrived.
    var onBought: (Int) -> Void = { _ in }
    @ObservedObject private var store = Store.shared
    @EnvironmentObject private var progress: ProgressStore

    var body: some View {
        VStack(spacing: 8) {
            Text("Or buy needles")
                .font(Theme.ui(12, .heavy))
                .foregroundStyle(Theme.quiet)
            HStack(spacing: 8) {
                ForEach(NeedlePack.allCases) { pack in
                    packButton(pack)
                }
            }
            if let message = store.message ?? store.needlesHint {
                Text(message)
                    .font(Theme.ui(12, .regular))
                    .foregroundStyle(Theme.quiet)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .task { await store.refresh() }
    }

    /// A pack without a price: a spinner while the App Store is asked; after a failed
    /// request a retry arrow, and tapping the pack asks again before buying.
    @ViewBuilder
    private func missingPrice(_ pack: NeedlePack) -> some View {
        if store.isLoading(store.load(of: pack)) {
            ProgressView().controlSize(.small)
        } else if store.load(of: pack).isFailure {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.quiet)
        } else {
            Text(verbatim: "…")
                .font(Theme.ui(13, .bold))
                .foregroundStyle(Theme.quiet)
        }
    }

    private func packButton(_ pack: NeedlePack) -> some View {
        let price = store.price(of: pack) ?? NeedlePacksRow.screenshotPrice(pack)
        return Button {
            Task {
                let before = progress.data.needles
                await store.buy(pack)
                if progress.data.needles > before { onBought(progress.data.needles - before) }
            }
        } label: {
            VStack(spacing: 3) {
                HStack(spacing: 4) {
                    NeedleIcon(size: 18)
                    Text("\(pack.needles)")
                        .font(Theme.ui(18, .heavy).monospacedDigit())
                        .foregroundStyle(Theme.ink)
                }
                if store.buyingPack == pack {
                    ProgressView().controlSize(.small)
                } else if let price {
                    Text(price)
                        .font(Theme.ui(13, .bold))
                        .foregroundStyle(Theme.quiet)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else {
                    missingPrice(pack)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(pack == .large ? Theme.button : Theme.grid, lineWidth: pack == .large ? 2.5 : 1.5)
            )
            .overlay(alignment: .top) {
                if pack == .large {
                    Text("Best value")
                        .font(Theme.ui(10, .heavy))
                        .foregroundStyle(Theme.buttonText)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Theme.button, in: Capsule())
                        .offset(y: -9)
                }
            }
        }
        .buttonStyle(.plain)
        // A pack whose price failed to load stays tappable: the tap asks the App Store again.
        .disabled(store.buyingPack != nil || (price == nil && !store.load(of: pack).isFailure))
        .accessibilityLabel(Text("\(pack.needles) needles"))
        .accessibilityValue(Text(price ?? ""))
    }
}

extension NeedlePacksRow {
    /// CI screenshots (and the App Review screenshot) show the US prices when the
    /// sandbox has no products yet. Release builds never do.
    static func screenshotPrice(_ pack: NeedlePack) -> String? {
        #if DEBUG
        guard Ads.screenshotMode else { return nil }
        switch pack {
        case .small: return "$0.99"
        case .medium: return "$1.99"
        case .large: return "$3.99"
        }
        #else
        return nil
        #endif
    }
}

/// Settings › Buy needles: the needle count and the packs.
struct NeedleShopView: View {
    @EnvironmentObject private var progress: ProgressStore
    @State private var reward: NeedleReward? = nil

    var body: some View {
        ZStack {
            shop
            if let reward {
                NeedleRewardBurst(reward: reward) {
                    if self.reward == reward { self.reward = nil }
                }
                .id(reward.id)
            }
        }
    }

    private var shop: some View {
        VStack(spacing: 14) {
            NeedleIcon(size: 48)
                .padding(.top, 24)
            Text("Needles in the box")
                .font(Theme.ui(15, .bold))
                .foregroundStyle(Theme.quiet)
            Text("\(progress.data.needles)")
                .font(Theme.title(40).monospacedDigit())
                .foregroundStyle(Theme.ink)
                .contentTransition(.numericText())
                .animation(.spring(response: 0.5, dampingFraction: 0.8), value: progress.data.needles)
            Text("A needle stitches the next three holes for you. Purl can open a fresh box.")
                .font(Theme.ui(15, .regular))
                .foregroundStyle(Theme.quiet)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
            NeedlePacksRow(onBought: { added in reward = NeedleReward(amount: added, total: progress.data.needles) })
                .padding(.top, 10)
            Spacer()
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
        .background(Theme.paper.ignoresSafeArea())
        .navigationTitle(Text("Buy needles"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

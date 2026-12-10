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
                Button {
                    Task { await store.buy() }
                } label: {
                    if store.busy {
                        ProgressView().tint(.white)
                    } else {
                        Text(store.removeAdsTitle)
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(store.busy)
                .padding(.horizontal, 24)
            }

            Button("Restore purchase") {
                Task { await store.restore() }
            }
            .font(Theme.ui(15, .bold))
            .foregroundStyle(Theme.quiet)
            .disabled(store.busy)
            .padding(.top, 14)

            if let message = store.message {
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
        .onAppear { Track.noAds("opened", source: source) }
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

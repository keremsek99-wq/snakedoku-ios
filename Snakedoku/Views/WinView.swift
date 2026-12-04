import SwiftUI

struct WinView: View {
    let session: Session
    let levelNumber: Int
    let seconds: Int
    let hints: Int
    let tier: Tier
    let dateKey: String?
    let onNext: () -> Void
    let onHome: () -> Void

    @EnvironmentObject var progress: ProgressStore

    private var time: String { String(format: "%d:%02d", seconds / 60, seconds % 60) }

    private var hintText: String {
        hints == 0 ? "no hints" : (hints == 1 ? "1 hint" : "\(hints) hints")
    }

    var body: some View {
        VStack(spacing: 18) {
            Text("🐍")
                .font(.system(size: 52))
            Text(headline)
                .font(.system(.title, design: .rounded).weight(.heavy))
                .foregroundStyle(Theme.ink)
            Text("\(time) · \(hintText)")
                .font(.system(.title3, design: .rounded).monospacedDigit())
                .foregroundStyle(Theme.quiet)
            if case .daily = session {
                let streak = progress.streak()
                Text(streak > 1 ? "\(streak)-day streak" : "Come back tomorrow for a new one")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.snakeDark)
                ShareLink(item: shareText) {
                    Label("Share result", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
                Button("Done", action: onHome)
                    .buttonStyle(SecondaryButtonStyle())
            } else {
                Button("Next level", action: onNext)
                    .buttonStyle(PrimaryButtonStyle())
                Button("Home", action: onHome)
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.paper.ignoresSafeArea())
    }

    private var headline: String {
        switch session {
        case .daily: return "Daily solved"
        case .levels: return "Level \(levelNumber) solved"
        }
    }

    private var shareText: String {
        let day = dateKey ?? ""
        let flawless = hints == 0 ? " · no hints" : ""
        return "Snakedoku \(day) 🐍\n\(tier.label) · \(time)\(flawless)\nOne line. Every cell. In order."
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Theme.snakeDark, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

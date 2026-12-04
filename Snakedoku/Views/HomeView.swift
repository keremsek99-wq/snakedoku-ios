import SwiftUI

enum Route: Hashable {
    case daily(String)
    case levels(Int)
    case solvedLevel(Int)
}

struct HomeView: View {
    @EnvironmentObject private var progress: ProgressStore
    @State private var routes: [Route]

    init(initialRoutes: [Route] = []) {
        _routes = State(initialValue: initialRoutes)
    }

    private var todayKey: String { PackStore.dayKey(Date()) }
    private var today: Puzzle? { PackStore.shared.daily(for: Date()) }

    var body: some View {
        NavigationStack(path: $routes) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Snakedoku")
                            .font(.system(size: 40, weight: .heavy, design: .rounded))
                            .foregroundStyle(Theme.ink)
                        Text("One line. Every cell. In order.")
                            .font(.headline)
                            .foregroundStyle(Theme.quiet)
                    }
                    .padding(.top, 12)

                    dailyCard
                    levelsCard
                    rulesCard
                }
                .padding(20)
            }
            .background(Theme.paper.ignoresSafeArea())
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .daily(let key):
                    GameView(session: .daily(key: key))
                case .levels(let n):
                    GameView(session: .levels, startLevel: n)
                case .solvedLevel(let n):
                    GameView(session: .levels, startLevel: n, autoSolve: true)
                }
            }
        }
        .tint(Theme.snakeDark)
    }

    private var dailyCard: some View {
        let result = progress.result(for: todayKey)
        let streak = progress.streak()
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Today's puzzle", systemImage: "calendar")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Theme.snakeDark)
                    Spacer()
                    if streak > 0 {
                        Text("🔥 \(streak)")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Theme.ink)
                    }
                }
                Text(Date().formatted(.dateTime.weekday(.wide).month(.wide).day()))
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(Theme.ink)
                Text(today.map { "\($0.tier.label) · \($0.rows)×\($0.cols)" } ?? "")
                    .font(.subheadline)
                    .foregroundStyle(Theme.quiet)
                if let result {
                    Text("Solved in \(String(format: "%d:%02d", result.seconds / 60, result.seconds % 60))")
                        .font(.headline)
                        .foregroundStyle(Theme.snakeDark)
                } else {
                    NavigationLink(value: Route.daily(todayKey)) {
                        Text("Play today's puzzle")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
            }
        }
    }

    private var levelsCard: some View {
        let next = progress.data.level
        let tier = PackStore.shared.level(next)?.tier.label ?? ""
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                Label("Levels", systemImage: "square.grid.3x3.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.snakeDark)
                Text("Level \(next)")
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(Theme.ink)
                Text("\(tier) · \(progress.data.levelsSolved) solved")
                    .font(.subheadline)
                    .foregroundStyle(Theme.quiet)
                NavigationLink(value: Route.levels(next)) {
                    Text(next == 1 ? "Start" : "Continue")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    private var rulesCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("How to play")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.snakeDark)
                rule("1", "Start at 1 and drag to grow the snake.")
                rule("2", "Eat the numbers in order: 1, 2, 3…")
                rule("3", "Fill every cell and finish on the last number.")
                rule("↩", "Drag back over the snake to undo. Walls block the way.")
            }
        }
    }

    private func rule(_ mark: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(mark)
                .font(.caption.weight(.heavy))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Theme.fruit, in: Circle())
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Theme.ink)
        }
    }
}

struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
    }
}

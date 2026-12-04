# Snakedoku (working name)

**One line. Every cell. In order.** Drag a snake from 1, eat the numbers in order, fill every cell
and finish on the last number. A daily puzzle shared by everyone plus a 1,000-level ladder.
Every puzzle has exactly one solution, proven by the generator.

| Path | What |
| --- | --- |
| `Snakedoku/` | SwiftUI app (iOS 17). XcodeGen: `xcodegen generate` |
| `Snakedoku/Core/` | Puzzle model, `PathBoard` (drawing rules), pack loader, progress |
| `Snakedoku/Resources/` | `levels.json` (1,000 levels), `daily.json` (one per day, 2026-12-07 .. 2028-12-31) |
| `SnakedokuTests/` | Drawing rules, every bundled solution plays through, streaks |
| `pipeline/` | Generator (`zipgen.py`), pack builder, pack checker |

## Levels

`pipeline/zipgen.py` builds a random Hamiltonian path (backbite moves from a zigzag, SplitMix64 seed),
numbers a subset of its cells, then runs a solver until the path is the only solution: each
alternative solution gets a wall or a number that rules it out. Interior numbers are then removed
one by one while the solution stays unique. Same seed, same puzzle.

| Tier | Grid | Numbers | Walls |
| --- | --- | --- | --- |
| Warm-up | 5×5 | 8+ | 0 |
| Easy | 6×6 | 9+ | 0 |
| Medium | 7×7 | 7+ | up to 2 |
| Hard | 8×8 | 6+ | up to 4 |

Daily difficulty follows the week: Mon–Tue easy, Wed–Fri medium, Sat–Sun hard.

```
python3 pipeline/build_packs.py     # rebuild both packs (~10 min on 2 cores)
python3 pipeline/check_packs.py     # validate; --all re-proves uniqueness for every puzzle
```

## Run

```
xcodegen generate && open Snakedoku.xcodeproj
```

Debug launch arguments: `-seedState empty|sample`, `-screen home|daily|level|solved`, `-level N`.

CI (`.github/workflows/build.yml`) builds, runs the unit tests and pushes simulator screenshots to the
`ci-screenshots` branch. `checks.yml` validates the packs on Linux. `testflight.yml` uploads a build
once the App Store Connect secrets exist (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`).

## App Store

App Store Connect: "Snakedoku: Number Path" (Apple ID 6843124768, SKU `snakedoku-ios`, English (U.S.)),
bundle id `com.keremsekerci.snakedoku`, In-App Purchase enabled. Home-screen name stays "Snakedoku".
TestFlight: run `testflight` from the Actions tab, or push a tag `testflight-<anything>`.

## Not in v0.1 yet

Ads (AppLovin MAX) and the No Ads purchase, Game Center leaderboards and challenges, home-screen widget,
skins, localisation. The rules are a classic path puzzle; no third-party names or artwork are used.

## License

The source is public so the work can be followed; it is **not** open source.
© 2026 Kerem Sekerci. All rights reserved.

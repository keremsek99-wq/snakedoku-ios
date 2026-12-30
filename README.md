# Purl: Yarn Path Puzzle

The App Store app is **Purl: Yarn Path Puzzle** (home-screen name "Purl"). The repo, the Xcode
target and the bundle id keep their original Snakedoku names.

**One thread. Every hole. Buttons in order.** Purl is a yarn snake. Drag from button 1, sew the
buttons in order, pass through every hole once and finish on the last button. Each solved level
turns into a fabric patch (colours cut from the solution path) with its own five-note tune, and
24 patches make one chapter of Nine's memory quilt. A daily patch is shared by everyone.
Every puzzle has exactly one solution, proven by the generator.

Dead ends tangle the yarn: Düğüm the kitten paws at it, a spool goes (3 per level) and the yarn
winds back to the last button. Out of spools: a fresh spool (rewarded ad, placeholder until the
ad SDK lands) or try again. Needles (hints) stitch the next three holes.

| Path | What |
| --- | --- |
| `Snakedoku/` | SwiftUI app (iOS 17). XcodeGen: `xcodegen generate` |
| `Snakedoku/Core/` | Puzzle model, `PathBoard` (rules, tangles), pack loader, progress, sound, haptics |
| `Snakedoku/Story/` | Chapters and palettes, `PatchDesign` (patch runs, motifs, tunes) |
| `Snakedoku/Art/` | Purl, Nine and Düğüm drawn from code (small SVG path reader) |
| `Snakedoku/Views/` | Home quilt, game, patch and chapter screens, prologue, album, settings |
| `Snakedoku/Resources/` | `levels.json` (1,000 levels), `daily.json` (one per day, 2026-12-07 .. 2028-12-31) |
| `SnakedokuTests/` | Rules and tangles, every bundled solution plays through, patches and tunes, saved progress |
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

App Store Connect: "Purl: Yarn Path Puzzle" (Apple ID 6843124768, SKU `snakedoku-ios`, English (U.S.)
and Turkish), bundle id `com.keremsekerci.snakedoku`. Home-screen name "Purl". Version 1.0, build 4.
`Snakedoku/PrivacyInfo.xcprivacy` is the app-level privacy manifest (AdMob data types, tracking,
UserDefaults reason CA92.1); CI prints it and the SDK manifests after each build.
TestFlight: run `testflight` from the Actions tab, or push a tag `testflight-<anything>`.

## Not in 1.0 yet

Memories for chapters 4-10, a translated interface, a home-screen widget, Game Center challenges,
level-funnel analytics. The rules are a classic path puzzle; no third-party names or artwork are used.

## License

The source is public so the work can be followed; it is **not** open source.
© 2026 Kerem Sekerci. All rights reserved.

## Ads, purchase, Game Center

- **Ads:** Google AdMob (`Snakedoku/Services/Ads.swift`, the only file that imports the Google SDKs).
  The iOS tracking prompt first, then Google's consent step (UMP; its form only where the law asks
  for it, at most 8 s of waiting), then the SDK. Nothing from Google runs before the tracking
  answer, and the prompt waits for no network answer. From 1.5.3 the prompt comes on the first
  launch, about a second after the first screen has settled, on iPhone and iPad (App Review
  rejected 1.5.2 for not finding the prompt); a prompt iOS drops is asked again on the next foreground. The first session still shows no ads. Rewarded ads give a fresh spool or two needles; interstitials show between levels
  from level 11, at most one every 120 seconds, never for No Ads owners.
  The IDs live in `project.yml` (`ADMOB_APP_ID`, `ADMOB_REWARDED_UNIT`, `ADMOB_INTERSTITIAL_UNIT`):
  Debug uses Google's public test IDs, Release uses the real AdMob app (publisher
  `pub-6137122529945841`). TestFlight installs (sandbox receipt) still request Google's demo ad
  units, so only App Store installs show real ads. The GDPR (UMP) and IDFA messages are published
  in the AdMob console; `app-ads.txt` is live at https://keremsek99-wq.github.io/app-ads.txt.
- **Public pages:** privacy, terms and support are served from the `gh-pages` branch
  (https://keremsek99-wq.github.io/snakedoku-ios/). `docs/` on `main` mirrors them.
- **No Ads:** StoreKit 2, product `com.keremsekerci.snakedoku.noads` (one-time). Settings and the
  patch screen (from level 11) open the purchase sheet; restore is in Settings.
- **Product ids:** `StoreCatalog` in `Store.swift` (No Ads + needle packs `needles10/30/80`), pinned by
  `StoreTests` and mirrored in `Config/Purl.storekit` for StoreKit Testing in Xcode (choose it in the
  scheme's StoreKit Configuration to test purchases locally). Its prices are the US sandbox prices seen in
  CI screenshots (No Ads $3.99, needles $0.99 / $1.99 / $3.99); App Store Connect is the source of truth.
  Unit tests read the file but don't start a StoreKit Testing session: it would stay on the CI simulator
  and the screenshots would show the file's prices.
- **Game Center:** daily time leaderboard `com.keremsekerci.snakedoku.daily_time`
  (seconds, +30 s per needle; first solve of the day only). The daily patch changes at 00:00 UTC,
  the same moment the leaderboard resets.

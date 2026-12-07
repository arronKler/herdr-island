# Contributing to Herdr Island

Thanks for contributing to Herdr Island. Before opening a pull request, review the architecture
rules and local workflow below (see also [`AGENTS.md`](AGENTS.md) and [`README.md`](README.md)).

## Repository layout

```text
Sources/IslandCore   Pure state machine. No AppKit, Carbon, Herdr, or I/O.
Sources/HerdrKit     Herdr adapter: CLI, Unix socket, DTOs, installer, Ghostty focus.
Sources/IslandApp    AppKit + SwiftUI shell: panels, menu bar, hotkeys, render harness, settings.
Tests/               IslandCoreTests, HerdrKitTests, IslandAppTests.
Scripts/             Packaging, release gate, site asset generation, tap bump.
site/                Bilingual product website deployed via GitHub Pages.
```

## Architectural boundaries

Three structural rules govern changes across the codebase:

1. **`IslandCore` stays pure.** `HerdrKit` parses every Herdr fact into an `Agent` at the boundary;
   state transitions live in `IslandReducer`; views render the `IslandPresentation` produced by
   `IslandPresenter`. Do not import AppKit or Herdr into `IslandCore`.
2. **Submission rules live once.** `DeliveryPolicy.resolve` and `DeliveryPolicy.evaluate` in
   `Sources/IslandCore/Delivery.swift` decide where a task goes and whether it may be sent. Both
   the presenter and the reducer call them so UI and behavior stay in sync.
3. **The compose surfaces share one card.** Lock, drop, and summon all render
   `DeliveryComposerCard` in `Sources/IslandApp/DeliveryComposerCard.swift`. Fixes to shared
   composer behavior belong there rather than in an individual host panel.

Additional invariants:

- **Network & privacy:** No telemetry, no analytics, no persistent background service, login item,
  or LaunchAgent. Network access is limited to Sparkle update checks (`UpdateController`) and the
  user-triggered Herdr installer (`HerdrInstaller`). Any change to read/write or network paths
  must also update `site/what-it-reads.html` and `site/zh/what-it-reads.html`.
- **Safety:** Island never auto-approves blocked agents.
- **UI & key routing:** Keep new surfaces on `Theme` in `Sources/IslandApp/Theme.swift` (dark-only,
  4px spacing scale), use the official brand marks from `Sources/IslandApp/DesignMarkData.swift`,
  and route standard text-editing keys (`⌘A`, `⌘C`, `⌘X`, `⌘Z`, `⌘V`) through
  `IslandEditKeys.forward` and `ComposerPaste` in panel hosts.

## Local build and test

Requires macOS 14 or later and Swift 6 (`swift-tools-version: 6.0`).

```bash
swift build
swift test
Scripts/make-app.sh          # release build, assemble build/HerdrIsland.app, ad-hoc sign
```

### Live and opt-in tests

- Tests named `testLive…` skip automatically unless a real Herdr socket and disposable pane are
  supplied. A skipped test does not establish live coverage.
- Live benchmarks are opt-in:
  ```bash
  ISLAND_BENCHMARK_READS=1 swift test --filter TaskCreationPerformanceTests/testLiveReadTransport
  ISLAND_BENCHMARK_CREATE=1 swift test --filter TaskCreationPerformanceTests/testLiveTaskCreation
  ```
- Real key-equivalent paste tests require a window server:
  ```bash
  ISLAND_COMPOSER_WINDOW_TEST=1 swift test --filter ComposerPasteInteractionTests
  ```

## UI render fixtures and site checks

If you change UI layout or visual presentation, regenerate the render fixtures and site assets in
order, then validate local links:

```bash
.build/debug/HerdrIsland --render /tmp/herdr-render
python3 Scripts/make-site-shots.py /tmp/herdr-render site
python3 Scripts/make-og-cards.py site
python3 Scripts/check-site.py site
```

Note that CI smoke-renders on a GPU-less `macos-15-intel` runner, so the main `--render` path must
not mount an `NSWindow`. Window-dependent layout checks belong in the `--render-window-check` child
process (see [`AGENTS.md`](AGENTS.md)).

## Commit messages

Use conventional `type: summary` prefixes:

- `feat:` — new user-facing capability
- `fix:` — bug fix
- `test:` — tests or render/performance verification
- `docs:` — documentation or website copy
- `chore:` — maintenance or tooling
- `ci:` — GitHub Actions workflows or CI configuration

## Pull requests

1. Keep changes focused and preserve existing comments/docstrings unrelated to your change.
2. Run `swift test` (and `python3 Scripts/check-site.py site` if `site/` changed).
3. Complete the checklist in [`.github/PULL_REQUEST_TEMPLATE.md`](.github/PULL_REQUEST_TEMPLATE.md).
4. By contributing, you agree to abide by our [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md) and license
   your contributions under the [MIT License](LICENSE).

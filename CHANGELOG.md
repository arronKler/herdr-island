# Changelog

All notable changes to Herdr Island are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.4.0] - 2026-12-07

### Added

- Droplet drag-and-drop support for files, images, and selected text to open the shared delivery
  composer.
- `⌘V` paste support in delivery cards for copied images (saved as private local PNG attachments)
  and Finder file references, plus standard text-editing key routing (`⌘A`, `⌘C`, `⌘X`, `⌘Z`, `⌘V`)
  via `IslandEditKeys`.
- Menu bar **投递剪贴板内容…** action to open a delivery draft from the current clipboard.
- macOS Services integration (**Services → 交给 Herdr Island**) for selected text and Finder files,
  with selection quick-draft actions (**总结 / 解释 / 翻译**) when the prompt is empty.
- Open-source CI workflow (`.github/workflows/ci.yml`), GitHub issue/PR templates, `AGENTS.md`,
  `CONTRIBUTING.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, and `CHANGELOG.md`.

### Fixed

- Encoded site screenshots as lossless WebP (eliminating 4:2:0 chroma subsampling and VP8 ringing
  on dark UI text) and constrained the README hero screenshot to its 616pt logical width for sharp
  1:1 Retina rendering.

## [0.3.4] - 2026-11-16

### Added

- `⌘K` shortcut to open the recipient picker and keyboard navigation within the recipient list.
- Performance benchmark measuring the recipient picker against a large agent fleet, plus a
  window-settled render check for the picker.

### Changed

- Documented the Homebrew tap trust steps, the tap's daily update workflow, `bump-tap.sh`, and
  Homebrew coverage in the FAQ and uninstall docs.

### Fixed

- Kept the recipient picker list constrained on screen.
- Kept the render harness off Metal on GPU-less Intel CI runners, mounted the harness window without
  ordering it on screen, and isolated `--render-window-check` into a child process.
- Allowed `Scripts/bump-tap.sh` to run without a preconfigured git identity.

## [0.3.0] - 2026-11-12

### Added

- Global `⌃⌥⏎` summon composer at the pointer, carrying frontmost window context into the draft.
- Dedicated Updates page in the Settings window.
- Summon render fixtures, regenerated 2× site screenshots and share cards, and Homebrew tap docs.

### Changed

- Shared the window list across window-aware surfaces.

## [0.2.2] - 2026-11-12

### Fixed

- Verified downloadable app bundles during release checks and ensured `Resources` inside
  `HerdrIsland.app` are writable at startup.

## [0.2.1] - 2026-11-12

### Added

- Universal macOS builds (`arm64` and `x86_64`), compiled one architecture slice at a time.
- Verified one-click Herdr installer at first launch and a dedicated download page on the website.
- MIT `LICENSE`.

### Changed

- Simplified install progress/platform paths, quarantine/checksum instructions, and Chinese site copy.

### Fixed

- Loaded brand assets from the packaged app bundle (`fix(brand)`).
- Passed the app path before `-verify` to `lipo` during universal build verification.

## [0.2.0] - 2026-11-12

### Added

- Signed automatic updates via Sparkle (`appcast.xml` EdDSA signing).
- Sticky main-agent drop composer and live single-pane terminal view powered by `SwiftTerm`.
- Bilingual product website (`site/`), current field docs, English `README.md`, and
  `README.zh-CN.md`.

### Fixed

- Kept the completion peek countdown inside the card and tied to its hold state.

## [0.1.0] - 2026-11-10

### Added

- Initial release of Herdr Island with notch status ears, completion peek, deck, detail view, quick
  task panel, and release pipeline.

[Unreleased]: https://github.com/arronKler/herdr-island/compare/v0.4.0...HEAD
[0.4.0]: https://github.com/arronKler/herdr-island/compare/v0.3.4...v0.4.0
[0.3.4]: https://github.com/arronKler/herdr-island/compare/v0.3.0...v0.3.4
[0.3.0]: https://github.com/arronKler/herdr-island/compare/v0.2.2...v0.3.0
[0.2.2]: https://github.com/arronKler/herdr-island/compare/v0.2.1...v0.2.2
[0.2.1]: https://github.com/arronKler/herdr-island/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/arronKler/herdr-island/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/arronKler/herdr-island/releases/tag/v0.1.0

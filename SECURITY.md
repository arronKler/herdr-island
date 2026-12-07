# Security Policy

## Supported Versions

Security fixes are applied to the latest release on the `main` branch.

| Version | Supported |
| --- | --- |
| Latest release (`main`) | Yes |
| Older releases | No (please update via Sparkle or GitHub Releases) |

## Reporting a Vulnerability

Please report security vulnerabilities **privately** using GitHub Security Advisories:

- <https://github.com/arronKler/herdr-island/security/advisories/new>

Do **not** open a public GitHub issue for security bugs, and never paste tokens, credentials,
private source code, or full sensitive window screenshots into public issues.

Please include:

- The Herdr Island version (from **Settings → Environment**) and macOS version
- A clear description of the vulnerability and reproduction steps
- Any relevant `--log <path>` output with sensitive paths and secrets redacted

## Security & Privacy Model

Herdr Island is designed around strict local-only boundaries:

- **Never auto-approves blocked agents:** Island never sends `y`, `Enter`, or any confirmation key
  to unblock an agent. Automatic delivery routes through `herdr agent prompt`, which refuses
  blocked agents.
- **Local-only data:** Prompts, screenshots, pasted images, and attachments remain on your Mac.
  There is no account, telemetry, analytics, or persistent background service / LaunchAgent.
  - Window captures are stored under `~/Library/Application Support/HerdrIsland/Captures/` (newest
    50 retained).
  - Pasted images are stored under `~/Library/Caches/HerdrIsland/TerminalImages/` (`0700` directory,
    `0600` files, capped at 16 MB / 40 megapixels, cleaned up after 7 days).
  - The clipboard is read only on explicit user action (`⌘V` paste or **投递剪贴板内容…**).
- **Documented network access only:** Network requests occur in exactly two places:
  1. **Automatic updates (`UpdateController` / Sparkle):** Checks the EdDSA-signed `appcast.xml` on
     GitHub over HTTPS once a day (or on manual check) and verifies update archives against the
     bundled EdDSA public key.
  2. **Herdr installer (`HerdrInstaller`):** Only after you explicitly click Install in the setup
     card, fetches `herdr.dev/latest.json` and downloads the verified archive it references.

For the full read/write and permission inventory, see
[What it reads](https://arronkler.github.io/herdr-island/what-it-reads.html).

## Release Verification & Signing Caveat

- Prebuilt universal (`arm64` + `x86_64`) releases on GitHub are **ad-hoc signed and not
  notarized** with an Apple Developer ID. macOS Gatekeeper requires manual approval on first launch,
  and macOS may re-prompt for Screen Recording or Automation permissions after an update.
- Each GitHub Release publishes a `.sha256` digest alongside `HerdrIsland-<version>.zip`, and Sparkle
  updates are verified with an EdDSA signature.

# Two editions from one codebase

**Decided:** 2026-12-10

## What
- **App Store edition** (`PilotLightAppStore` scheme, `APP_STORE` flag): sandboxed, app group for the CLI socket, user-selected read-only file access. Everything except lid-closed mode and the bundled CLI.
- **Direct download** (`PilotLight` scheme): not sandboxed, bundles the `SMAppService` root helper and the `pilotlight` CLI. Signed with Developer ID and notarized for release.

## Why
- Mac App Store apps "must be appropriately sandboxed" and may not request root privileges ([App Review Guidelines 2.4.5](https://developer.apple.com/app-store/review/guidelines/#hardware-compatibility)).
- Lid-closed mode needs root. `kIOPMAssertPreventUserIdleSystemSleep` documents that "the system may still sleep for lid close" (IOPMLib.h in the macOS 26 SDK). The only switch that stops lid sleep is `pmset disablesleep`, which writes a root-only setting.
- Amphetamine has the same split: its lid features ship as a separate download (Amphetamine Enhancer, later Power Protect) because of the sandbox (`docs/research/amphetamine.md`, finding 9).
- Testing on 2026-12-10 showed the sandboxed build working: IOKit assertions, power source reads, `IOPMCopyAssertionsByProcess`, process names, the app-group socket and the CLI all worked. macOS shows the sandboxed app's assertion name as empty in `pmset -g assertions`.
- Corporate IT often blocks the App Store, and users have asked for a DMG or Homebrew install (`docs/research/open-source-repos.md`), so the direct download matters for its own sake.

## Revisit when
- Apple allows a sandboxed way to keep a closed MacBook awake on battery.
- App Review rejects the App Store edition for something specific to keep-awake apps.

## History
- 2026-12-10: chosen after the owner asked for App Store submission.

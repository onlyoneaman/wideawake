# Working on Wide Awake

macOS menu bar app (Swift 6, SwiftUI + AppKit), a CLI and a root helper. Read README.md for what it does and docs/decisions/ for why it is built this way.

## Build and test
- `swift test`: core library and CLI tests. Run before every commit.
- `xcodegen generate` after adding or removing files; the Xcode project is generated and git-ignored.
- `xcodebuild -project WideAwake.xcodeproj -scheme WideAwake build` (direct download) and `-scheme WideAwakeAppStore build` (sandboxed App Store edition). Build both after changing anything under App/.
- Lid-closed mode needs a team-signed build: copy Config/Local.xcconfig.example to Config/Local.xcconfig.

## Layout
- Sources/WideAwakeCore: sessions, safety, triggers, IOKit readers, control socket, settings. Logic goes here, with tests.
- Sources/wideawake: the CLI. Every app action and setting must stay reachable from it.
- App/: the app. `APP_STORE` compiles the sandboxed edition, which has no lid helper and no bundled CLI.
- Helper/: the root helper. Keep it tiny; it only toggles `pmset disablesleep`.

## Rules
- Read power state from the I/O Registry (PowerRegistry), never by parsing `pmset` output, and never run `pmset` on the main thread.
- UI copy: short plain sentences, no em dashes, no marketing filler.
- Keep files under about 500 lines; split by concern.

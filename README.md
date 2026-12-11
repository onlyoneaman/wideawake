# Wide Awake

[![Latest release](https://img.shields.io/github/v/release/onlyoneaman/wideawake)](https://github.com/onlyoneaman/wideawake/releases/latest)
[![Homebrew](https://img.shields.io/badge/homebrew-onlyoneaman%2Ftap-orange)](https://github.com/onlyoneaman/homebrew-tap)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue)](#install)
[![Tests](https://github.com/onlyoneaman/wideawake/actions/workflows/test.yml/badge.svg)](https://github.com/onlyoneaman/wideawake/actions/workflows/test.yml)
[![License: MIT](https://img.shields.io/github/license/onlyoneaman/wideawake)](LICENSE)

Wide Awake keeps your Mac awake, then lets it sleep. It's a menu bar app for macOS 14 and later, with a command line tool, Shortcuts actions and a URL scheme. Free and open source under the MIT license.

<img src="docs/images/menu.png" width="320" alt="The Wide Awake menu with a timed session and an app session running">

## Install

- **Direct download** (lid-closed mode and the `wideawake` command included): [latest release](https://github.com/onlyoneaman/wideawake/releases/latest). Signed with Developer ID and notarized by Apple.
- **Homebrew** (same build, and puts `wideawake` on your PATH): `brew install --cask onlyoneaman/tap/wideawake`
- **Mac App Store:** in review.

## What it does

- **Sessions.** Stay awake for 15 minutes to 8 hours, until a time of day, or until you turn it off. Add time to a running timer. Keep the screen on too, or only the Mac.
- **While something runs.** Stay awake while an app is open, while a file or download keeps changing, or while a Terminal command runs (`wideawake run -- make build`). Several sessions can run at once; each one shows in the menu with its time left.
- **Lid closed.** Stay awake with the lid shut, on battery too, and the Mac locks as the lid closes (direct download only, see below).
- **Safety.** Every session ends when the battery reaches a floor you pick (10% by default). Lid-closed mode pauses when the Mac runs hot, below its own battery level, or when unplugged if you ask. The built-in screen turns off when the lid closes, and when a lid session ends with the lid shut the Mac goes to sleep.
- **Triggers.** Stay awake on its own while an app is open, while plugged in, above a battery level, while an external display or a named drive is connected, or during a schedule. A short power dropout doesn't end a trigger.
- **When it ends.** A session can put the Mac to sleep, lock it, or shut it down once it ends by itself (time up, command finished, app quit), if nothing else is keeping the Mac awake. Shut down waits a minute so you can cancel by starting a session (direct download only).
- **Drives.** Optionally keep external and network drives from spinning down or disconnecting during sessions (direct download only).
- **When the screen locks.** Keep running, let the screen sleep, or end sessions.
- **What's keeping your Mac awake.** A window (and `wideawake why`) listing every app holding the Mac awake and which app started it. It also warns when AlDente is running, since AlDente 1.40 can switch sleep back on and end lid-closed mode.
- **Automation.** Every action and setting is in the CLI. Links like `wideawake://on?duration=90m` work from Raycast, Alfred or scripts. Shortcuts, Siri and Spotlight get Keep Mac Awake, Keep Mac Awake Until, Toggle, Add Time, Let Mac Sleep, Is Mac Kept Awake and What's Keeping My Mac Awake, plus a Focus filter. `wideawake mcp` is an MCP server for AI agents (`claude mcp add wideawake -- wideawake mcp`).
- **Stats.** How long it has kept the Mac awake, how much of that with the lid closed, and the longest session, in About Wide Awake and `wideawake stats`. Stored on the Mac only.
- **Managed settings.** Organizations can cap session length and turn off lid-closed mode or keep-screen-on with a configuration profile. See [docs/managed-settings.md](docs/managed-settings.md).
- **Survives restarts.** On first launch it asks whether to open at login (Settings › General changes it later). Timers and indefinite sessions come back after a crash or restart. Quitting from the menu ends them.

## Editions

| | Mac App Store | Direct download |
|---|---|---|
| Sessions, triggers, safety, diagnostics, Shortcuts, links | Yes | Yes |
| Lid-closed mode | No | Yes |
| Sleep, lock or shut down when a session ends; keep drives awake | No | Yes |
| `wideawake` CLI bundled | No (install it from the direct download) | Yes, Settings › Automation › Install |

Mac App Store apps must be sandboxed and may not ask for root privileges ([App Review Guidelines 2.4.5](https://developer.apple.com/app-store/review/guidelines/#hardware-compatibility)). Lid-closed mode needs one, because no app-level API stops lid sleep: IOKit's own header says `PreventUserIdleSystemSleep` still lets the system "sleep for lid close". The App Store build is the same code compiled with `APP_STORE`, sandboxed, without the helper.

## Command line

```sh
wideawake on                        # until turned off
wideawake on 2h --display           # 2 hours, screen on
wideawake on --until 18:30 --lid    # until 6:30 pm, lid closed allowed
wideawake run -- npm run build      # awake while the command runs; exits with its status
wideawake run --then sleep -- ./backup.sh   # then sleep, if nothing else keeps the Mac awake
wideawake wait 4242                 # awake until process 4242 exits
wideawake app "Final Cut Pro"       # awake while an app is open
wideawake watch ~/Downloads/big.iso --idle 2m
wideawake extend 30m
wideawake off                       # end the main session; --all ends every session
wideawake status --json
wideawake why                       # what's keeping the Mac awake
wideawake triggers add --name "Editing" --app "Final Cut Pro" --on-power
wideawake triggers add --name "Work" --schedule "weekdays 9:00-18:00" --display
wideawake settings                  # list; `settings set countdown off`, `settings set shortcut ctrl+opt+cmd+a`
wideawake open settings lid         # menu | settings [tab] | diagnostics
wideawake lid install               # direct download: add the lid helper
```

`run`, `wait` and `watch` keep a connection open to the app for as long as they run. If the command is killed, the connection closes and the session ends; if the app isn't running, the CLI starts it, and if it can't, the CLI holds the Mac awake itself. Shell completions: `wideawake --generate-completion-script zsh`.

## For AI agents

Claude Code, Codex, Cursor and other agents can keep the Mac awake while they work. `wideawake agents` prints a short guide an agent can follow (run long commands with `wideawake run --label "..." -- <command>`, check state with `wideawake status --json`). The same text is in the menu under "Copy Instructions for AI Agents", in Settings › Automation, and at https://builders.tinkererslabs.com/wideawake/llms.txt.

## Links

```
wideawake://on?duration=90m&display=1&label=Render
wideawake://on?until=18:30
wideawake://on?app=com.apple.dt.Xcode   (while an app is open)
wideawake://toggle
wideawake://extend?duration=15m
wideawake://off            wideawake://off?all=1
wideawake://settings/lid   wideawake://diagnostics
```

Any web page can open a link, so links can't turn on lid-closed mode unless you allow it in Settings › Automation, and can never sleep, lock or shut down the Mac when a session ends.

## How lid-closed mode works

The helper (`Helper/main.swift`) is a LaunchDaemon registered with `SMAppService`. It does one thing: run `pmset -a disablesleep 1` while at least one connected app asks for lid-closed mode, and `0` when none does.

- It accepts connections only from the Wide Awake app signed by the same team (`setCodeSigningRequirement`).
- The XPC connection is the hold. If the app crashes or is force-quit, the connection drops and the helper turns sleep back on; if the lid is shut, it puts the Mac to sleep.
- A marker file records that the helper set the flag, so after a crash or restart it turns it back off at launch, and it never turns off a flag you set yourself.
- macOS resets the flag when the power source changes on Apple Silicon. The helper watches power changes and re-checks every 5 seconds, putting it back while a session needs it.
- State is read from the I/O Registry (`IOPMrootDomain`'s `SleepDisabled`, `AppleClamshellState`), not by parsing `pmset` output.

## Build

Requires Xcode 26 and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
cp Config/Local.xcconfig.example Config/Local.xcconfig   # set DEVELOPMENT_TEAM; needed for lid-closed mode
xcodegen generate
xcodebuild -project WideAwake.xcodeproj -scheme WideAwake build          # direct download edition
xcodebuild -project WideAwake.xcodeproj -scheme WideAwakeAppStore build  # App Store edition
swift test                                                                  # core library and CLI tests
```

The app group in `Sources/WideAwakeCore/Constants.swift` and the bundle ids in `project.yml` carry the author's team id; change them for your own builds. Both editions use the same bundle id. If you build both, macOS may send a link to either copy; the second copy hands it to the running one.

## Layout

```
Sources/WideAwakeCore   sessions, safety rules, triggers, IOKit readers, control socket, settings (tested)
Sources/wideawake  the CLI
App/                the menu bar app (AppKit status item, SwiftUI views, App Intents)
Helper/             the root helper for lid-closed mode
docs/research/      notes on Amphetamine, other keep-awake apps and their issue trackers
docs/decisions/     product and architecture decisions
```

## License

MIT. See [LICENSE](LICENSE).

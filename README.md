# Pilot Light

Pilot Light keeps your Mac awake, then lets it sleep. It's a menu bar app for macOS 14 and later, with a command line tool, Shortcuts actions and a URL scheme. Free and open source under the MIT license.

<img src="docs/images/menu.png" width="320" alt="The Pilot Light menu with a timed session and an app session running">

## What it does

- **Sessions.** Stay awake for 15 minutes to 8 hours, until a time of day, or until you turn it off. Add time to a running timer. Keep the screen on too, or only the Mac.
- **While something runs.** Stay awake while an app is open, while a file or download keeps changing, or while a Terminal command runs (`pilotlight run -- make build`). Several sessions can run at once; each one shows in the menu with its time left.
- **Lid closed.** Stay awake with the lid shut, on battery too (direct download only, see below).
- **Safety.** Every session ends when the battery reaches a floor you pick (10% by default). Lid-closed mode pauses when the Mac runs hot, below its own battery level, or when unplugged if you ask. The built-in screen turns off when the lid closes, and when a lid session ends with the lid shut the Mac goes to sleep.
- **Triggers.** Stay awake on its own while an app is open, while plugged in, above a battery level, while an external display or a named drive is connected, or during a schedule. A short power dropout doesn't end a trigger.
- **When the screen locks.** Keep running, let the screen sleep, or end sessions.
- **What's keeping your Mac awake.** A window (and `pilotlight why`) listing every app holding the Mac awake and which app started it.
- **Automation.** Every action and setting is in the CLI. Links like `pilotlight://on?duration=90m` work from Raycast, Alfred or scripts. Shortcuts, Siri and Spotlight get Keep Mac Awake, Keep Mac Awake Until, Toggle, Add Time, Let Mac Sleep, Is Mac Kept Awake and What's Keeping My Mac Awake, plus a Focus filter.
- **Survives restarts.** Timers and indefinite sessions come back after a crash or restart. Quitting from the menu ends them.

## Editions

| | Mac App Store | Direct download |
|---|---|---|
| Sessions, triggers, safety, diagnostics, Shortcuts, links | Yes | Yes |
| Lid-closed mode | No | Yes |
| `pilotlight` CLI bundled | No (install it from the direct download) | Yes, Settings › Automation › Install |

Mac App Store apps must be sandboxed and may not ask for root privileges ([App Review Guidelines 2.4.5](https://developer.apple.com/app-store/review/guidelines/#hardware-compatibility)). Lid-closed mode needs one, because no app-level API stops lid sleep: IOKit's own header says `PreventUserIdleSystemSleep` still lets the system "sleep for lid close". The App Store build is the same code compiled with `APP_STORE`, sandboxed, without the helper.

## Command line

```sh
pilotlight on                        # until turned off
pilotlight on 2h --display           # 2 hours, screen on
pilotlight on --until 18:30 --lid    # until 6:30 pm, lid closed allowed
pilotlight run -- npm run build      # awake while the command runs; exits with its status
pilotlight wait 4242                 # awake until process 4242 exits
pilotlight app "Final Cut Pro"       # awake while an app is open
pilotlight watch ~/Downloads/big.iso --idle 2m
pilotlight extend 30m
pilotlight off                       # end the main session; --all ends every session
pilotlight status --json
pilotlight why                       # what's keeping the Mac awake
pilotlight triggers add --name "Editing" --app "Final Cut Pro" --on-power
pilotlight triggers add --name "Work" --schedule "weekdays 9:00-18:00" --display
pilotlight settings                  # list; `settings set countdown off`, `settings set shortcut ctrl+opt+cmd+a`
pilotlight open settings lid         # menu | settings [tab] | diagnostics
pilotlight lid install               # direct download: add the lid helper
```

`run`, `wait` and `watch` keep a connection open to the app for as long as they run. If the command is killed, the connection closes and the session ends; if the app isn't running, the CLI starts it, and if it can't, the CLI holds the Mac awake itself. Shell completions: `pilotlight --generate-completion-script zsh`.

## Links

```
pilotlight://on?duration=90m&display=1&label=Render
pilotlight://on?until=18:30
pilotlight://toggle
pilotlight://extend?duration=15m
pilotlight://off            pilotlight://off?all=1
pilotlight://settings/lid   pilotlight://diagnostics
```

Any web page can open a link, so links can't turn on lid-closed mode unless you allow it in Settings › Automation.

## How lid-closed mode works

The helper (`Helper/main.swift`) is a LaunchDaemon registered with `SMAppService`. It does one thing: run `pmset -a disablesleep 1` while at least one connected app asks for lid-closed mode, and `0` when none does.

- It accepts connections only from the Pilot Light app signed by the same team (`setCodeSigningRequirement`).
- The XPC connection is the hold. If the app crashes or is force-quit, the connection drops and the helper turns sleep back on; if the lid is shut, it puts the Mac to sleep.
- A marker file records that the helper set the flag, so after a crash or restart it turns it back off at launch, and it never turns off a flag you set yourself.
- macOS resets the flag when the power source changes on Apple Silicon. The helper watches power changes and re-checks every 5 seconds, putting it back while a session needs it.
- State is read from the I/O Registry (`IOPMrootDomain`'s `SleepDisabled`, `AppleClamshellState`), not by parsing `pmset` output.

## Build

Requires Xcode 26 and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
cp Config/Local.xcconfig.example Config/Local.xcconfig   # set DEVELOPMENT_TEAM; needed for lid-closed mode
xcodegen generate
xcodebuild -project PilotLight.xcodeproj -scheme PilotLight build          # direct download edition
xcodebuild -project PilotLight.xcodeproj -scheme PilotLightAppStore build  # App Store edition
swift test                                                                  # core library and CLI tests
```

The app group in `Sources/PilotCore/Constants.swift` and the bundle ids in `project.yml` carry the author's team id; change them for your own builds. Both editions use the same bundle id. If you build both, macOS may send a link to either copy; the second copy hands it to the running one.

## Layout

```
Sources/PilotCore   sessions, safety rules, triggers, IOKit readers, control socket, settings (tested)
Sources/pilotlight  the CLI
App/                the menu bar app (AppKit status item, SwiftUI views, App Intents)
Helper/             the root helper for lid-closed mode
docs/research/      notes on Amphetamine, other keep-awake apps and their issue trackers
docs/decisions/     product and architecture decisions
```

## License

MIT. See [LICENSE](LICENSE).

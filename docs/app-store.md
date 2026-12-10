# App Store listing (App Store edition)

Draft for App Store Connect. The App Store edition has no lid-closed mode and no bundled CLI, so the copy doesn't mention either.

| Field | Value | Length |
|---|---|---|
| Name | Pilot Light: Keep Awake | 23 / 30 |
| Subtitle | Stop sleep with timers & rules | 30 / 30 |
| Keywords | caffeine,caffeinate,insomnia,nosleep,coffee,display,screen,battery,idle,stay,schedule,trigger,focus | 99 / 100 |
| Category | Utilities (secondary: Productivity) | |
| Price | Free | |
| Age rating | 4+ | |
| Support URL | https://builders.tinkererslabs.com/pilotlight/support/ | |
| Privacy Policy URL | https://builders.tinkererslabs.com/pilotlight/privacy/ | |
| Marketing URL | https://builders.tinkererslabs.com/pilotlight/ | |
| App Privacy | Data Not Collected | |

Keyword notes: Apple already indexes the words in the name and subtitle, so the keyword field doesn't repeat them (pilot, light, keep, awake, stop, sleep, timers, rules). "Mac" stays out of the name and subtitle: Apple trademarks there can draw a 5.2.5 rejection (see `~/.shared/guides/app-store-compliance-checklist.md`), and none of the category apps checked use it. No competitor names: guideline 2.3.7 rejects other apps' names in metadata.

## Promotional text (170)

A flame in your menu bar. Click it and your Mac stays awake for as long as you need, then goes back to its usual sleep schedule.

## Description

Pilot Light keeps your Mac awake for as long as you need, then lets it sleep.

Pick a time from the menu bar: 15 minutes to 8 hours, until a time of day, or until you turn it off. Add time to a running timer with one click. Keep the screen on too, or only the Mac.

STAY AWAKE WHILE SOMETHING RUNS
• While an app is open, like Final Cut Pro or a game
• While a download or export keeps changing, then sleep when it's done
• Several sessions at once, each with its time left

TRIGGERS
Stay awake on its own while an app is open, while plugged in, above a battery level, while an external display or a drive is connected, or during a schedule like weekdays 9 to 6.

SAFE BY DEFAULT
• Every session ends when the battery reaches 10%, or a level you pick
• When the screen locks: keep running, let the screen sleep, or end sessions
• Timers and sessions come back after a restart

WHAT'S KEEPING YOUR MAC AWAKE
See every app that is holding your Mac awake, and which app started it.

SHORTCUTS, SIRI AND FOCUS
Keep Mac Awake, Keep Mac Awake Until, Toggle, Add Time, Let Mac Sleep and Is Mac Kept Awake work in Shortcuts, Siri and Spotlight. Add the Focus filter to keep your Mac awake while a Focus is on. Links such as pilotlight://on?duration=90m work from Raycast, Alfred and scripts.

Free, with no ads, no accounts and no data collected. Pilot Light is open source under the MIT license.

## Review notes

Pilot Light keeps the Mac awake with IOKit power assertions (PreventUserIdleSystemSleep and PreventUserIdleDisplaySleep) while a session runs and releases them when it ends. To test: click the flame in the menu bar, choose 15m, then run `pmset -g assertions` in Terminal to see the assertion. The app makes no network requests and collects no data. It listens on a Unix socket in its app group container for a companion command-line tool that the user installs separately.

## Screenshots (macOS: 2880×1800 or 1440×900)

1. The menu with a timed session running and "Add +15m"
2. Several sessions: a timer, an app, a download
3. Triggers in Settings with two rules
4. "What's keeping your Mac awake"
5. Shortcuts actions in the Shortcuts app

# macOS keep-awake tools other than Amphetamine: survey and user feedback

Research date: 2026-12-10. Every fact below comes from a page, API response or repo I read on this date, unless it is marked **[unverified]**. App Store data comes from the iTunes Lookup API (`itunes.apple.com/lookup`) and the review blocks embedded in each `apps.apple.com` page. GitHub data comes from `gh`. The Reddit threads were read through fetchbean `tinyfish /fetch`, because reddit.com returned 403 to curl, Playwright and Chrome. After five threads Reddit started serving a captcha, so I stopped. The Reddit coverage is therefore partial (see "Method notes").

Most user feedback below is paraphrased, with a link to the source. Direct quotes are kept short.

---

## 0. A change that affects the premise

**Amphetamine is moving to a public GitHub repo, and its license says open source.** [x74353/Amphetamine](https://github.com/x74353/Amphetamine) is licensed GPL-3.0 and has 146 stars. Its README describes Amphetamine 6 as "a ground-up rebuild for macOS 27", in TestFlight beta, and as free with no tracking. PowerProtect v3.0.0-beta.1 was released there on 2026-12-09. However, the repo root currently contains only README, LICENSE, CLA.md, CONTRIBUTING.md, PRIVACY.md, TRADEMARKS.md and assets. **No source code is published yet.** Its issue tracker is active, with 26 open issues on 2026-12-10. Recent bugs include:
- the PowerProtect script runs every 5 s on macOS 27, so a gear icon flashes in the menu bar;
- Closed-Display Mode is silently dropped for timed sessions when no external display is attached;
- PowerProtect's `disablesleep` toggling may cause a black screen on wake.

A new "open-source app that beats Amphetamine" will be compared against an Amphetamine that calls itself open source.

---

## 1. Tool-by-tool survey

Legend: OSS = open source. "AS" = Apple Silicon. Dates are the current version's release date.

### KeepingYouAwake (newmarcel)
- **OSS / price:** MIT, free. 7,104 stars, 38 open issues. Distributed through GitHub, Homebrew cask and keepingyouawake.app. Not on the App Store.
- **Last release:** 1.6.8, 2025-09-12 (Tahoe icon). The main branch was last pushed 2026-08-15: it raised the minimum to macOS 12, updated Sparkle to 2.9.5 and fixed the deprecated launch API, but that work is not released yet. 1.6.7 (2025-07-18) shipped "External Display Fixes".
- **macOS / AS:** the README says 10.13+, and 1.6.8 is the last build for Big Sur and older. Native AS through the Homebrew universal build.
- **How it works:** it spawns `/usr/bin/caffeinate -di` (or `-i` when the display may sleep), adding `-t <secs>` and `-w <own pid>` (source: `KYASleepWakeTimer.m`).
- **Features** (from the app's string catalogs):
  - preset and custom durations, including indefinite, with a default used on click;
  - "Activate on Launch" and launch at login;
  - "Activate when an external display is connected";
  - "Allow the display to sleep";
  - "Deactivate when battery capacity is below" a threshold;
  - "Deactivate when Low Power Mode is enabled";
  - "Deactivate when switched to another user account";
  - "Quit when activation duration is over";
  - notifications on activation and deactivation;
  - pre-release update channel;
  - custom icons, done by replacing image files (wiki).
- **Automation:** URL scheme `keepingyouawake:///activate[?seconds=|minutes=|hours=]`, `/deactivate`, `/toggle`. The parameters cannot be combined ([Automation.md](https://github.com/newmarcel/KeepingYouAwake/blob/main/Documentation/Automation.md)). No AppleScript ([#43](https://github.com/newmarcel/KeepingYouAwake/issues/43), open since 2016), no Shortcuts actions, and no way to query state.
- **Not supported:** closed lid. The README says no, citing macOS limits and thermal reasons. Also no schedules, no "until time", no app triggers, no countdown in the menu bar.

### Lungo (Sindre Sorhus)
- **OSS / price:** closed source (`sindresorhus/Lungo` returns 404). $4 one-time on the App Store, also on Setapp. Family Sharing supported.
- **Last release:** 2.8.3, 2026-09-15. Requires **macOS 26+**. Older builds exist for 10.13 through 15.
- **Features** ([sindresorhus.com/lungo](https://sindresorhus.com/lungo)):
  - timed or indefinite sessions with presets;
  - activate with left-click or right-click;
  - activate at launch;
  - global shortcut;
  - allow display sleep, either as a setting or per session;
  - "Deactivate when switching to battery";
  - "Allow sleep while screen is locked";
  - Shortcuts actions: Set Enabled State, and Adjust Time on macOS 27;
  - URL scheme `lungo:activate?hours=1&minutes=30`, `lungo:deactivate`, `lungo:toggle?minutes=10`;
  - `lungo-cli`, which reads state;
  - Raycast script commands.
- **Limitations the vendor states:**
  - Closed lid works only on a charger with an external display. Lungo says the App Store does not allow more.
  - A scheduled sleep, shutdown or restart wins over Lungo, and so does the logout timer.
  - Lungo does not keep Slack or Teams showing you as active.
  - No app or schedule triggers, no "until time", no custom durations in the UI. The vendor points users to Shortcuts for these.
  - No localization planned.

### Caffeine (original, IntelliScape, domzilla)
- **Original:** Lighthead Software (Tomas Franzén), 2006. Abandoned, and the App Store reviews below repeatedly mention it vanishing.
- **IntelliScape fork:** Michael Jones (IntelliScape Computer Solutions) took over in 2018 with Franzén's blessing. The domzilla README says the build for Yosemite through Catalina lives at intelliscapesolutions.com/apps/caffeine **[not fetched]**.
- **domzilla/Caffeine:** MIT, 797 stars, **issues disabled**. Version 1.6.4 released 2026-04-20, last push 2026-10-13. Requires macOS 11+. Download from caffeine-app.net.
- **Features:**
  - click the cup to toggle;
  - right-click or ⌘-click opens the menu with timeouts;
  - preferences: start at login, activate on start, default duration.
  That is all. The README says its pitch is simplicity.
- **Not supported:** closed lid, triggers, battery cutoff and scripting are not mentioned **[unverified absence; README only]**.

### Theine (App ahead GmbH, Martin Lexow)
- **OSS / price:** closed source. The App Store lookup says $3.99. The vendor page ([appahead.studio/apps/theine](https://appahead.studio/apps/theine/)) shows "8.99 US$". **This conflicts with the App Store, and I could not determine whether 4.x moved to an IAP.**
- **Last release:** 4.3, 2026-10-01. Requires macOS 15.6+. Size 36 MB, up from about 6 MB for single-purpose peers.
- **Features:**
  - keep awake, timed or indefinite;
  - hot key;
  - Shortcuts;
  - presets, with 4.3 adding an optional duration menu on left-click.
  - 4.x added **Hide Desktop** (covers desktop icons) and **Focus Dim** (dims windows behind the active one).
- **Limitations:**
  - Will not keep a closed MacBook awake without an external display, which the vendor attributes to "security reasons".
  - Reviews of 4.0 complain the presets got buried, there are more clicks, it feels "vibe coding", and memory climbs past 300 MB after 30 minutes. Older reviews mention the menu bar icon disappearing, a hot key lost after reboot, and repeated rating nags.

### Owly (FIPLAB)
- **OSS / price:** closed source. Free on the App Store. **[Unverified whether there are IAPs.]**
- **Last release:** 2.5, 2026-02-25, "completely rebuilt for macOS Tahoe". Requires macOS 11.5+.
- **Features:**
  - two modes: Display + System, and Display Only;
  - inline duration grid;
  - schedule with overnight support;
  - power connect and disconnect triggers;
  - app triggers;
  - battery threshold cutoff;
  - 10 icon colors;
  - optional countdown in the menu bar;
  - global shortcut;
  - launch at login;
  - toggle the Dock icon.
- **Limitations:** no closed lid on battery (a 3-star review from 2025-11 asks for it). An older review says "enabled for eternity" did not survive a reboot. No scripting is listed.

### Caffeinated (Yugen GmbH)
- **OSS / price:** closed source. $3.99 on the App Store.
- **Last release:** 3.3.0, 2026-10-19. Requires macOS 15+. Already lists fixes for macOS 27.
- **Features:**
  - one-click activation, left or right click;
  - timer with optional notifications;
  - duration slider;
  - global shortcut;
  - "allow screen saver", added after a user asked;
  - template icon that adapts to dark mode;
  - marketing that mentions "AI agents".
- **Limitations:** no closed lid stated. Reviews ask for a countdown in the menu bar, icon customization, and the ability to re-click the active duration to restart it. One review says the screen-saver mode still led to sleep.

### Jolt of Caffeine (Pocket Bits)
- Closed source, free. Version 1.13, 2026-10-22. Requires macOS 12+.
- **Features:** presets and custom durations, indefinite, countdown in the menu bar, low-battery threshold.
- **Limitations:** explicitly does not promise closed-lid operation. Cross-promotes the vendor's other apps; 1.13 removed the automatic promo windows. Reviews say it took 3 clicks to start, a nag dialog appeared on turn-off, and the icon is hard to see on a dark wallpaper.

### Sleep Control Centre (Pavlo Liashenko; reviews call it "antiSleep", likely its former name **[inferred]**)
- **OSS / price:** closed source. Free with a Pro unlock. One 2018 review mentions a "$3.99" yearly subscription; another mentions a "pro family version".
- **Last release:** 2.27, 2025-01-30, "Fixed some bugs". Requires macOS 11+. Size 0.8 MB.
- **Features (the broadest of any surveyed app):**
  - keep awake: system, display and external displays, Wi-Fi, audio in and out, disks, external media, Bluetooth;
  - timers;
  - display fade;
  - mouse-movement emulation;
  - triggers: AC, Wi-Fi, external display, external storage, critical battery, close lid;
  - manual actions: sleep, display sleep, screensaver, lock;
  - AppleScript.
- **Limitations, from reviews:**
  - Too complex: one review says system vs display switches confuse users who just think "on/off".
  - Pro items shown greyed out ("nagware").
  - Closed-lid mode broke when unplugging (2020 review).
  - "Doesn't work on any of my 3 Macs" (2018).
  - USB drives disconnecting on wake (2018).

### NoSleep (integralpro)
- **OSS / price:** GPL-2.0, free. 883 stars. **The README says the project is deprecated and points to `pmset` / `caffeinate`.** Last push 2024-06-25. 1.5.2 is referenced in issue #52.
- **How it worked:** a kernel extension that blocked closed-lid sleep, with a menu bar toggle and separate AC and battery settings.
- **AS:** kexts need reduced security on AS. One user got it working by compiling an `arm64e` slice ([#52](https://github.com/integralpro/nosleep/issues/52)). The 1.5.2 build still reported "kext not loaded" for testers ([#54](https://github.com/integralpro/nosleep/issues/54)).
- **Legacy:** its issues are the best record of what closed-lid users want (section 2).

### InsomniaX (semaja2)
- Closed-lid and idle-sleep blocker that used a kext or `pmset` hack. Softpedia's changelog ends at 2.1.8 (2014-10-11). SourceForge lists an update on 2023-07-10 **[unverified; no version given]**. No evidence of AS or modern macOS support. Treat it as dead.

### Jiggler (Stick Software) and App Store mouse jigglers
- **Jiggler:** free and GPL, source on GitHub per the vendor. Version 1.10 adds macOS 26 compatibility for "Zen jiggle" ([sticksoftware.com](https://www.sticksoftware.com/software/Jiggler.html)). Modes:
  - jiggle while busy;
  - jiggle while a chosen app runs;
  - jiggle only after an idle period;
  - legacy disc-burn and iTunes modes.
- **App Store clones, all 2025-2026:** Mouse Jiggler – Mouse Mover (free, 3.5.4), Auto Mouse Jiggler Mover (free), Jiggler: Cursor Accessibility (free), Mouse Jiggler – Shake Cursor ($0.79), "Mouse Jiggler Undetectable". The number of them shows demand for *presence* (Teams/Slack status, corporate lock timers), not just sleep prevention. One Reddit user moved to a hardware USB jiggler because the OS sees it as a real mouse ([r/macapps uu1b94](https://www.reddit.com/r/macapps/comments/uu1b94/amphetamine_app_fails_to_prevent_mac_from_sleeping/)).

### Raycast / Alfred extensions
- **Raycast "Coffee"** ([raycast.com/mooxl/coffee](https://www.raycast.com/mooxl/coffee)): 171,082 installs, updated 2026-12-03, works on macOS and Windows. Nine commands:
  - Caffeinate, Decaffeinate, Toggle;
  - "Caffeinate for …";
  - **"Caffeinate Until"** (natural-language time);
  - **"Caffeinate While"** an app runs;
  - **Schedule Caffeination** from natural language ("Monday and Thursday from 09:00 to 14:00");
  - Status;
  - a status menu bar item.

  Its menu bar **shows caffeination held by other apps or terminals**. It can also auto-caffeinate when Raycast starts and allow the screen saver.
- **Limitations:** a Reddit user says Raycast/Alfred sessions do not survive a reboot unless re-run ([r/macapps 1ndzuk5](https://www.reddit.com/r/macapps/comments/1ndzuk5/the_apps_i_use_to_attempt_to_keep_my_macbook_pro/)). "Sleepless" was not checked **[unverified]**.
- **Alfred:** Redditors mention "Caffeinate" and "Coffee Coffee" workflows **[not opened]**.

### Small free App Store apps (2024-2026)
- **Stay Awake** (Farid Ahmad): free, version 1.3 (2026-02-16), macOS 15+, 223 KB. Toggle only, with emoji icon sets.
- **Simple Sleep Control** (Antoine Chosson): free, version 3.1 (2026-07-15), macOS 13+.
  - display or system modes;
  - stays awake while up to 4 chosen apps run;
  - timer of 1 min to 6 h, or until a clock time;
  - countdown in the menu bar;
  - battery threshold, with an option to sleep immediately when reached;
  - lock or screensaver while staying awake;
  - persists across unlock and restart;
  - **VoiceOver-optimized UI and 9 languages**.

  It is the most complete free App Store option found.
- **Others** (listings only, not evaluated): CoffeeTea (free, 2026-11-20), Insomniacs ($1.99, 2026-07-03), "Caffeine ." ($1.99, 2024), "NEVER SLEEP – Even Lid Closed!" (2021, likely stale).

### New closed-lid open-source projects (2024-2026)
This is where current energy is. Almost all of them flip `pmset disablesleep`:
- **[Awayke](https://github.com/daemonphantom/Awayke):** 99 stars, created 2026-05. One-click lid-close toggle; orange icon means lid sleep is disabled. The author's [r/SideProject post](https://reddit.com/r/SideProject/comments/1thn9iy/built_my_first_macos_app_a_oneclick_toggle_to) says the reason was typing a password for `sudo pmset` every time, and Amphetamine's lid setting being buried. A commenter mentions agents mid-task.
- **[lidle](https://github.com/hl2199/lidle):** 0 stars, MIT. A root LaunchDaemon ticks every 60 s, holds `disablesleep` for an "awake window" after lid close, idle, or monitor disconnect, then releases it ([post](https://reddit.com/r/MacOS/comments/1un147d/lidle_a_slim_tool_to_that_keeps_your_mac_awake)).
- **[Let It Brew](https://github.com/ruban-24/letitbrew):** Apache-2.0, 25 stars. Holds wake while Claude Code, Codex, OpenCode or Copilot CLI sessions run, using their hooks. The author's motive was forgetting Amphetamine on after agents finished and coming back to a dead battery ([post](https://www.reddit.com/r/MacOS/comments/1w1q4fi/i_used_amphetamine_app_for_years_so_i_built_a/)).
- **[LidLifter](https://github.com/realJoshByrnes/LidLifter):** a LaunchDaemon plist for caffeinate on AC. 24 stars.
- **[chai](https://github.com/lvillani/chai):** 127 stars, pushed 2026-10.
- **Also seen in search snippets only [unverified]:** LidAwake, Lidward, StayAwake, "Awake" (SideProject, deleted post; its author says it uses `pmset -a disablesleep`), MacRest (the opposite: finds apps silently keeping the Mac awake), Evergreen (keeps Teams on Available).

### Built-in: `caffeinate` and `pmset`
- **`caffeinate`** (man page read locally):
  - `-d` display, `-i` idle system, `-m` disk, `-s` system (**AC only**);
  - `-u` declare the user active (wakes the display; 5 s default timeout);
  - `-t` timeout, `-w pid` wait for a process;
  - `caffeinate <cmd>` holds the assertion for the command's lifetime.

  Limitations: no UI, does not survive logout or reboot, does not prevent clamshell sleep without AC plus an external display.
- **`pmset`:** `pmset -g assertions` lists who holds what. **`disablesleep` is not in `man pmset`** (checked locally; also noted in [nosleep#48](https://github.com/integralpro/nosleep/issues/48)). `sudo pmset -a|-b disablesleep 1` is the de facto closed-lid switch used by Awayke, lidle and Amphetamine's PowerProtect. It needs root, persists until reset, and blocks *all* sleep including manual sleep.

### Windows reference: PowerToys Awake
([learn.microsoft.com](https://learn.microsoft.com/en-us/windows/powertoys/awake), updated 2026-11-17)
- **Modes:** Passive (use power plan), Indefinite, Timed interval, **Expirable at a date/time**. A separate **"Keep screen on"** switch; by default the system stays awake but displays may turn off.
- **Lock screen rule:** when the PC is locked, Awake stops holding the display but keeps the system awake. This is a clear default for KYA's top issue.
- **Tray:** a distinct icon per mode (passive, timed, expirable, indefinite) and a tooltip naming the mode.
- **CLI:**
  - `--display-on true|false`;
  - `--time-limit <secs>`;
  - `--expire-at <datetime>`;
  - **`--pid <PID>`** ends when the process ends;
  - **`--use-parent-pid`** ends with the parent;
  - `--use-pt-config`, which watches `settings.json` live;
  - with no arguments, it stays awake indefinitely.
- **Config:** a `customTrayTimes` dictionary in `settings.json` sets the tray presets. Does not modify the power plan; uses thread execution-state requests.

---

## 2. User feedback

### 2a. KeepingYouAwake: top issues by reactions×2 + comments
(163 issues total; [full list](https://github.com/newmarcel/KeepingYouAwake/issues))

| Score | Reactions / comments | Issue | State |
|---|---|---|---|
| 41 | 16 / 9 | [#98 Option to disable while screen is locked](https://github.com/newmarcel/KeepingYouAwake/issues/98) | open since 2018 |
| 30 | 11 / 8 | [#104 Auto-activate when plugged into power](https://github.com/newmarcel/KeepingYouAwake/issues/104) | open |
| 24 | 10 / 4 | [#138 Allow display to sleep while staying awake](https://github.com/newmarcel/KeepingYouAwake/issues/138) | shipped in 1.5.2 |
| 23 | 0 / 23 | [#92 Doesn't work on High Sierra](https://github.com/newmarcel/KeepingYouAwake/issues/92) | closed |
| 22 | 10 / 2 | [#161 Activate until <time>](https://github.com/newmarcel/KeepingYouAwake/issues/161) | open |
| 21 | 0 / 21 | [#25 Prevent sleep but allow screen saver](https://github.com/newmarcel/KeepingYouAwake/issues/25) | closed |
| 18 | 3 / 12 | [#220 Not working on macOS 15](https://github.com/newmarcel/KeepingYouAwake/issues/220) | closed |
| 18 | 9 / 0 | [#211 KYA disables itself sometimes](https://github.com/newmarcel/KeepingYouAwake/issues/211) | closed |
| 18 | 8 / 2 | [#189 Creating a schedule](https://github.com/newmarcel/KeepingYouAwake/issues/189) | open |
| 18 | 8 / 2 | [#100 Menu bar icon not intuitive](https://github.com/newmarcel/KeepingYouAwake/issues/100) | closed, won't change |
| 17 | 3 / 11 | [#83 Closed lid + external screen + no AC ("cat owners")](https://github.com/newmarcel/KeepingYouAwake/issues/83) | closed |
| 14 | 4 / 6 | [#57 Icon not as clear as Caffeine](https://github.com/newmarcel/KeepingYouAwake/issues/57) | closed |
| 13 | 5 / 3 | [#84 Activate when external display plugged in](https://github.com/newmarcel/KeepingYouAwake/issues/84) | closed (shipped) |
| 12 | 0 / 12 | [#43 Toggle via AppleScript](https://github.com/newmarcel/KeepingYouAwake/issues/43) | open since 2016 |
| 12 | 3 / 6 | [#185 App stops working sometimes](https://github.com/newmarcel/KeepingYouAwake/issues/185) | closed |
| 12 | 3 / 5 | [#190 Keyboard shortcut](https://github.com/newmarcel/KeepingYouAwake/issues/190) | open |
| 9 | 4 / 1 | [#154 Show remaining time in menu bar](https://github.com/newmarcel/KeepingYouAwake/issues/154) | open |
| 9 | 2 / 5 | [#172 Disable on/off notifications](https://github.com/newmarcel/KeepingYouAwake/issues/172) | open |
| 7 | 2 / 3 | [#157 Remaining duration went negative after sleep](https://github.com/newmarcel/KeepingYouAwake/issues/157) | open |
| 6 | 2 / 2 | [#177 "Allow display to sleep" vs locking is unclear](https://github.com/newmarcel/KeepingYouAwake/issues/177) | open |

What the comments add:
- **#98:** users split in two. Some want sleep once the screen is locked, to save battery and turn monitors off at night. Others use KYA *precisely* to keep large external displays on while locked, because they are slow to re-sync. The maintainer prefers the second, so the answer is an option.
- **#104:** a user wants KYA to come back on when power is reconnected after the low-battery cutoff fired. Battery cutoff exists, but auto re-enable does not.
- **#211:** an indefinite session sometimes turns off on its own while plugged in at 100% (Sonoma 14.2.1, KYA 1.6.5). The reporter suspects a conflict with Finder's own caffeinate.
- **#220 and #185:**
  - the process runs but no menu bar icon appears (Sequoia, Ventura);
  - it won't quit without a force quit;
  - a Homebrew reinstall fixed it for one user;
  - an M2 Air in clamshell on battery won't stay awake.

  The maintainer's reply: closing the lid "is not a supported use case at all".
- **#157:** after a laptop sleeps mid-session, the timer shows -16 h and the Mac then stays awake with displays lit overnight. A 2026 comment traces it to a wall-clock `fireDate` in `KYASleepWakeTimer`.
- **#100 and #57:** the empty vs filled cup is unclear compared with Caffeine's steam. The maintainer declined to change it and pointed to a custom-icons wiki.
- **#189:** a workaround is to schedule `open -g keepingyouawake:///activate` from Shortcuts. This shows the URL scheme is the escape hatch for missing features.
- **#172:** a commenter argues user-initiated toggles should never notify, only automatic events should. The maintainer agreed.
- **#177:** users don't know whether "allow display to sleep" also locks the Mac.

### 2b. NoSleep: top issues
(48 total; [list](https://github.com/integralpro/nosleep/issues))

| Reactions / comments | Issue |
|---|---|
| 7 / 11 | [#52 Works on M1 if you compile the kext as arm64e](https://github.com/integralpro/nosleep/issues/52) |
| 11 / 3 | [#46 Doesn't work under Catalina](https://github.com/integralpro/nosleep/issues/46) (a user moved to Hammerspoon + `pmset -b disablesleep`, another to Amphetamine) |
| 7 / 5 | [#27 Auto-disable timer](https://github.com/integralpro/nosleep/issues/27) |
| 4 / 9 | [#36 Two icons in tray after install](https://github.com/integralpro/nosleep/issues/36) |
| 0 / 14 | [#41 1.5.0 invalid on 10.14.3](https://github.com/integralpro/nosleep/issues/41) |
| 0 / 12 | [#9 Lock screen does not work on lid close](https://github.com/integralpro/nosleep/issues/9) (also [#14](https://github.com/integralpro/nosleep/issues/14), [#30](https://github.com/integralpro/nosleep/issues/30)) |
| 5 / 0 | [#48 `pmset disablesleep` does the same thing; it is undocumented](https://github.com/integralpro/nosleep/issues/48) |
| 1 / 7 | [#54 1.5.2 says kext not loaded](https://github.com/integralpro/nosleep/issues/54) |
| 1 / 3 | [#2 Don't disable low-battery hibernate](https://github.com/integralpro/nosleep/issues/2) |
| 1 / 0 | [#25 NoSleep prevents manual sleep](https://github.com/integralpro/nosleep/issues/25) |

What the comments add:
- **#27 is the "bag" problem.** The opening post warns of damage if a discrete-GPU MacBook goes into a bag with NoSleep on. Two commenters say most of their use is walking to another room with the lid shut without dropping connections. They then forget it is on and carry the laptop home awake in a bag.
- **#2:** if the battery drains to zero while sleep is blocked, the safe-sleep image is lost. The proposal is to auto-disable at critical battery, on by default.
- **#9, #14, #30:** users expect lid close to *lock the session* even while the Mac stays awake. Every NoSleep version broke this on a new macOS release.

### 2c. App Store reviews (Mac)
The public RSS feed (`itunes.apple.com/us/rss/customerreviews/id=…/json`) returns **no entries for Mac apps**; I tested 8 apps. Reviews below come from the review blocks embedded in each apps.apple.com page, about 10 "featured" reviews per app, so this is a small sample. Star averages read as 0 in the API.
- **Lungo** ([id1263070803](https://apps.apple.com/us/app/id1263070803)): mostly 5★ for simplicity and the animation. One 3★ (2017): displays never turned off after a manual screensaver while Lungo was on, and support didn't reply. The developer later added "allow display sleep".
- **Owly** ([id882812218](https://apps.apple.com/us/app/id882812218)):
  - Asks for the timer to start from *last activity* rather than when it was set (2018).
  - Keeps a smart TV connected over HDMI from sleeping (2020).
  - One user uses it to **beat a corporate 3-minute forced lock** while working from home (2020).
  - "Not always on after rebooting" despite the forever setting (2017).
  - 3★ (2025-11): wants clamshell **without the charger**.
- **Theine** ([id955848755](https://apps.apple.com/us/app/id955848755)):
  - 4★ (2026-09) "So So Update": presets got buried in 4.0.
  - (2026-11) 4.0 feels "vibe coding"; more clicks to pick a length; **memory over 300 MB after about 30 minutes**.
  - Icon keeps disappearing from the status bar (2023).
  - Global hot key lost after reboot (2020).
  - Repeated review prompts (2018, 2021).
- **Caffeinated** ([id1362171212](https://apps.apple.com/us/app/id1362171212)):
  - Praised for an enabled/disabled icon that reads in both light and dark mode (2023).
  - Asks: re-click the active duration to restart it; countdown in the menu bar; icon customization (2021); bring back the steam (2019).
  - Keeps USB audio interfaces from dropping on M1 sleep (2024).
  - Allowing the screen saver still led to sleep (2019).
- **Jolt of Caffeine** ([id1437130425](https://apps.apple.com/us/app/id1437130425)):
  - 3 clicks to start, and a "still having trouble?" dialog on turn-off (2019).
  - Icon hard to see on a dark wallpaper (2026-05).
  - Wants custom default durations such as 8.5 h (2022, 2023).
  - Used by a church to keep presentation iMacs awake, with a hot key (2019).
- **Sleep Control Centre** ([id946798523](https://apps.apple.com/us/app/id946798523)):
  - System vs display is confusing; too many options (2017).
  - "Nagware" Pro items (2018).
  - Closed lid broke after unplugging and replugging (2020).
  - Does not work on 3 Macs (2018).
  - USB drives disconnect on wake (2018).
  - Praised for closed-lid home-server use (2021).

### 2d. Reddit (5 threads read in full, plus search snippets)
- [Is Amphetamine still the best? (2022)](https://www.reddit.com/r/macapps/comments/tgxtnu/is_amphetamine_still_the_best_app_to_prevent_sleep/):
  - Top reply: just use `caffeinate -d`. The follow-up: how do you make it sleep again?
  - A user notes the **built-in display stays lit with the lid closed under Amphetamine** (battery drain) and asks for a display-off clamshell mode.
  - An M1 Pro user on Sonoma says Amphetamine interfered with screen-saver settings.
  - Apps people mention: Theine, Lungo, Owly, Coca (activates only on battery), Coffee Buzz, Jiggler, Alfred Caffeinate.
- [Amphetamine alternative? (2023)](https://www.reddit.com/r/macapps/comments/14w4699/amphetamine_alternative_suggestion/): clamshell without the adapter fails on an M2 Air. The Amphetamine developer replied with 5.3 notes:
  - on AS, connecting or disconnecting power broke Closed-Display Mode;
  - the fix needs a script plus admin auth;
  - 5.3 forces the built-in display to sleep when folded, to prevent burn-in.
- [Amphetamine clamshell issue (2024)](https://www.reddit.com/r/macapps/comments/1ecbrj5/anyone_else_facing_this_issue_with_the/): any port event (power or display) silently kills closed-lid mode until you restart the session. The fix (Power Protect) was "pretty hard to find".
- [The apps I use to (attempt) to keep my MBP awake (2025)](https://www.reddit.com/r/macapps/comments/1ndzuk5/the_apps_i_use_to_attempt_to_keep_my_macbook_pro/):
  - A user stacks Amphetamine, Amphetamine Enhancer and Caffeine as a "second layer". This signals distrust that a single app works.
  - Replies say they all just add an assertion.
  - Pain point: the caffeinate, Raycast and Alfred options don't survive reboots.
- [Best deployable app (r/macsysadmin, 2024)](https://www.reddit.com/r/macsysadmin/comments/1guqh2a/best_deployable_app_to_keep_macs_awake_ondemand/): a school wants a mass-deployable app **not named "Amphetamine"**. Suggestions: Jolt, KYA, Lungo, Owly, or a LaunchDaemon around `caffeinate`.
- [Amphetamine alternatives (2024)](https://www.reddit.com/r/macapps/comments/1afb8g7/amphetamine_mac_app_alternatives/): asks about clamshell unplugged with an external monitor. Answers: KYA, Caffeinated, the Raycast Coffee extension, an Alfred workflow.
- **Search snippets only [unverified context]:**
  - an r/homeoffice "teaspoon on the trackpad" hack to stay Active in Teams;
  - r/overemployed asking about staying active on Slack;
  - "Evergreen" keeps Teams on Available (2026-09);
  - BetterTouchTool + Amphetamine lid triggers (2022);
  - MacRest 2.0 (2026-09) finds hidden assertion holders.

---

## 3. Themes

### Wanted, and no tool does it well
1. **Closed lid on battery, reliably and safely, on Apple Silicon.** Sources: KYA #83 and #185, the Owly 2025 review, three Reddit threads, the NoSleep issues, and the 2026 wave of Awayke, lidle and others. Vendors either refuse it (KYA, Lungo, Theine, Jolt) or do it fragilely:
   - Amphetamine's mode breaks on any power or display change and needs a separately downloaded helper;
   - NoSleep's kext is dead;
   - `pmset disablesleep` needs a password each time and blocks manual sleep too.
2. **Guard rails for a forgotten session.** Sources: NoSleep #27 (bag), Let It Brew's dead-battery origin story, NoSleep #2, KYA #98. Wanted:
   - time-boxed closed-lid sessions;
   - auto-release at low battery, plus re-arm on plug-in (KYA #104);
   - lock on lid close;
   - built-in display off when folded.
   Nobody offers a "lid closed + no external display + on battery means warn, then sleep after N minutes" rule, or any thermal check.
3. **"Until a clock time" and schedules.** KYA #161 and #189, and Lungo lists both as not built in. Only Owly, Simple Sleep Control, Raycast Coffee and Amphetamine have them.
4. **Tie the session to work, not to a guess.** Wanted: while a PID, command, app, download or coding agent is running. `caffeinate -w` and PowerToys `--pid` do this, but no menu bar app exposes "attach to a running process" with a picker except Amphetamine (an Amphetamine issue asks for PID mode too). Agent-aware sessions (Let It Brew) are a 2026 niche.
5. **Presence vs sleep.** Users conflate staying awake with staying "Available" in Teams or Slack, and with beating corporate lock timers (Owly review, the jiggler clones, the teaspoon hack). Lungo explicitly says it does not do this. Doing it raises MDM and policy questions (see 3d).

### Recurring bugs
- The app silently turns off, or holds the wrong state, after sleep, wake, reboot or user switch:
  - KYA #211, #157 (negative timer);
  - Owly not on after reboot;
  - Theine hot key lost after reboot;
  - Amphetamine closed-lid lost after a port event.
- Menu bar icon missing while the process runs: KYA #220 and #185, Theine 2023, Amphetamine issue on Tahoe 26.6.2.
- Every macOS major release breaks something (KYA #92, #60, #194, #220; NoSleep Catalina, High Sierra, M1). Kext and private-API tools die first.
- Display behavior: the display won't sleep after a manual screensaver (Lungo), screen-saver mode still sleeps (Caffeinated), screen saver interference (Amphetamine on Sonoma).
- USB and external drives dropping across sleep (Caffeinated is liked *because* it prevents this; SCC is hated for causing it).

### UX complaints
- **Icon clarity:** KYA #100 and #57, Jolt's dark-wallpaper review, Caffeinated's "bring back the steam" and its praised dual-mode icon, Owly's 10 colors.
- **No countdown at a glance:** KYA #154, Caffeinated review. Owly, Jolt and Simple Sleep Control added one.
- **Too many clicks:** Jolt's 3 clicks, Theine 4.0's buried presets. Users want one click to start the default and one click to stop.
- **Noise:** notifications on manual toggles (KYA #172), review nags (Theine), promo dialogs (Jolt), greyed-out Pro items (SCC).
- **Jargon:** system vs display vs lock is not understood (SCC review, KYA #177). PowerToys' "Keep screen on" switch plus a lock-screen rule is the clearest model found.
- **Bloat:** Theine 4 at 36 MB and over 300 MB RAM, adding unrelated features.

### Corporate and MDM
- School IT wants a neutral name and a deployable pkg (r/macsysadmin).
- A user beats a forced 3-minute lock with Owly. A new app should take a stance: honor MDM screen-lock policy, or expose it, but not market evasion.
- None of the surveyed apps documents managed-preferences (configuration profile) keys **[none found; not exhaustively checked]**.

---

## 4. Method notes and gaps
- **Reddit:** curl, Playwright and Claude in Chrome (site blocked) all failed. fetchbean tinyfish read 7 threads, then hit a "Prove your humanity" wall, and I stopped rather than retry. Threads not read in full: MacRest 2.0, the BetterTouchTool lid thread, the Evergreen/Teams post, LidAwake, Lidward.
- **App Store:** the Mac RSS review feed is empty; the embedded featured reviews are a biased sample, about 10 per app. Rating averages are unavailable.
- **Not fetched:** the IntelliScape Caffeine page, InsomniaX's current site, the "Sleepless" Raycast extension, Theine's pricing model, Owly IAPs. Antisleep is treated as Sleep Control Centre's former name, based on reviewer wording only.
- Raw data: `/private/tmp/claude-501/s/275053373471/scratchpad/data/` (kya.json, nosleep.json, kya_detail.txt, nosleep_detail.txt, appstore.txt, kya_src/).

# Amphetamine (Mac App Store id937984704): feature inventory, user complaints, sandbox limits

Research date: 2026-12-10. Every claim below cites what was read. Items marked **[unverified]** were not confirmed from a primary source.

## 0. Headline facts that change the competitive picture

1. **Amphetamine 5.x has not shipped an update in three years.** The current App Store build is 5.3.2, released 2023-11-10 (iTunes lookup API, `currentVersionReleaseDate: 2023-11-10`). Version history: 5.3 (2023-08-24), 5.3.1 (2023-11-08), 5.3.2 (2023-11-10); before that 5.2.2 (2021-05-29). Minimum macOS on the listing is 10.13.
2. **Amphetamine 6 exists as a TestFlight beta for macOS 27, and the developer has relicensed it under GPL-3.0.** The repo `x74353/Amphetamine` was reorganized on 2026-12-09 ("Reorganize the repository for Amphetamine 6 and the new PowerProtect") and its README now says Amphetamine 6 is "a ground-up rebuild for macOS 27", that "Amphetamine 6 and PowerProtect for Amphetamine 6 are licensed under the GNU General Public License", and that source "is planned to be published here". The Amphetamine 5 App Store app remains for earlier macOS. Source: https://github.com/x74353/Amphetamine (README, commits, TRADEMARKS.md).
   - TestFlight link in README: https://testflight.apple.com/join/rDcVRnge
   - PowerProtect for Amphetamine 6 beta 1 was released 2026-12-09: https://github.com/x74353/Amphetamine/releases/tag/powerprotect-v3.0.0-beta.1
   - TRADEMARKS.md: name "Amphetamine", "PowerProtect" and the orange pill icon are reserved; forks must use their own name and icon; a US trademark application is stated.
   - Implication: a GPL fork is legally possible once source lands, but any GPL-derived code forces GPL on our app. An independently written app has no such constraint.
3. **Amphetamine 6 is already targeting the AI-agent use case** with "signals" (named on/off flags set via `amphetamine://signal?name=build&state=on`), a "Copy Prompt/Hook" button for Claude Code, Cursor and Codex, and signals that "expire on its own" so a crashed tool cannot hold the Mac awake. Several small open-source competitors launched in 2026 around exactly this use case (Section 4.3).
4. **The developer's support site is dead.** `https://iffy.freshdesk.com/support/solutions` returns a Freshdesk 404 "no helpdesk" page (fetched 2026-12-10). Archived copies exist on the Wayback Machine (snapshots from 2026-05/06). App Store reviews from 2026 complain the support link is broken (Section 2).
5. **The US App Store page currently shows no rating summary** ("This app hasn't received enough ratings or reviews to display an overview"; lookup API `userRatingCount: 0`). In January 2021 the developer reported "over 1,400 reviews and a 4.8 out of 5.0 rating in the US Mac App Store" and "over 432,800" downloads (https://github.com/x74353/SaveAmphetamine). Why the rating summary is now empty is not known **[unverified cause]**. The per-review RSS feed still returns reviews.

---

## 1. Feature inventory (Amphetamine 5.x, current 5.3.2)

Primary sources:
- App Store description and full version history (apps.apple.com US page HTML, fetched 2026-12-10; release notes 4.0.1 to 5.3.2).
- iTunes lookup API: `https://itunes.apple.com/lookup?id=937984704&country=us`.
- Developer knowledge base (archived): AppleScript Documentation, Amphetamine 101, "Amphetamine Does Not Keep My Mac Awake", "My Mac's Display Is Not Sleeping", "App or Process Missing...", "Notifications In Amphetamine", "Amphetamine Does Not Launch at Login" (Wayback snapshots of iffy.freshdesk.com, 2026-04 to 2026-06).
- GitHub: x74353/Amphetamine-Enhancer, x74353/Amphetamine-Power-Protect, x74353/Amphetamine-Expanded-Process-Detection, x74353/CDMManager-Sample, x74353/Amphetamine and their issues.

### 1.1 Core mechanism
- Sessions apply IOKit power assertions: "one to keep your display awake (optional), and one to keep your system awake (required)" (KB "Amphetamine Does Not Keep My Mac Awake").
- Assertion names visible in `pmset -g assertions`: `PreventUserIdleDisplaySleep named: "Amphetamine - Display (Single Use)"` and `"Amphetamine - Display (Trigger)"` (KB "My Mac's Display Is Not Sleeping"); system assertion `PreventUserIdleSystemSleep "Amphetamine (Trigger - System)"` (GitHub issue Amphetamine-Expanded-Process-Detection #4). PowerProtect 6 looks for an assertion named "Amphetamine PowerProtect".
- Bundle id `com.if.Amphetamine`; prefs at `~/Library/Containers/com.if.Amphetamine/Data/Library/Preferences/com.if.Amphetamine.plist` (issue Amphetamine #27, Enhancer #7).
- Amphetamine "cannot wake a Mac that is already in a system sleep state" and Triggers do not run while asleep (KB).

### 1.2 Session types (manual)
From the App Store description and release notes:
- **Indefinitely** (default duration is indefinite; changeable in Preferences > Sessions > Non-Trigger Sessions, per KB "Amphetamine 101").
- **For a duration**: predefined durations in the menu plus custom/"Other Time" durations; custom Default Duration.
- **Until a clock time** ("Other Time/Until" window; "Added ability to use 'clock time' for sessions", 4.1; 12/24-hour support).
- **While a file is downloading** (4.x; 4.2 added a custom timeout and "% of file downloaded, if available (downloads via Safari should support this)").
- **While an app is running** (picker with search field; "Don't show helper apps or processes in list" checkbox; Process Discovery script needed to see non-app processes, see 1.4).
- **Extend a timed session** (5.2).
- 1-click start/end: right-click (or left-click, configurable) the menu bar icon starts a session with the default duration; again ends it (KB "Amphetamine 101"; 4.1.5 note "Reverts default behavior to left-click opens Amphetamine's menu, per Apple's requirements").
- "Current Session" menu item to change the running session's behavior (5.0).

Per-session options (App Store description, "During a keep-awake session, choose to allow or prevent"):
- Display sleep
- Screen saver activation (with a customizable delay, and an exceptions list of apps; 4.1.5 added a Screen Saver Exception for Screen Sharing/VNC/Remote Desktop)
- System sleep when built-in display is closed (Closed-Display Mode)
- Automated mouse cursor movement
- Locking of the screen

Session-end and lifecycle options (release notes and issue reports):
- Auto-end session if battery falls below a threshold ("Auto-end session if your Mac's battery is low"; 4.1.4 notes mention "battery monitoring ... threshold").
- "Automatically end non-Trigger sessions when Mac is manually put to sleep" (5.0); the related preference is called "End Sessions On Forced Sleep" in prefs (Power-Protect issue #13).
- Option to stop all sessions when Fast User Switching (4.1).
- Start Session At Launch, Start Session On Wake (pref names quoted in Power-Protect issue #13).
- Allow display sleep when screen is locked (5.0.1, macOS 10.14+).

### 1.3 Triggers (automatic sessions)
A Trigger is a named set of criteria; Triggers can be reordered for priority (4.1), each has its own display-sleep, screen-saver delay (4.1.4) and closed-display setting, and when manually ending a Trigger session there is "an option to reactivate after a set time" (4.1). Triggers cannot share names (5.0).

Criterion types, from the App Store description plus release notes (names as Amphetamine used them where known):
1. **Displays** (external display connected; "Ignore Built-In Display" option; renamed from "External Displays" in 4.2)
2. **Display Mirroring** (4.1.5)
3. **USB device** connected
4. **Bluetooth device** connected
5. **App** running
6. **App running and frontmost**
7. **Battery & Power Adapter** (charging, battery above a threshold, power adapter connected or "not connected"; and/or operator; renamed from "Power" in 5.0)
8. **IP Address** (incl. ranges and IPv6, 5.0)
9. **Wi-Fi network** (SSID; 5.3.1 added a Location Services request for Wi-Fi name on Sonoma)
10. **Cisco AnyConnect VPN** (renamed from "VPN Service" in 5.0)
11. **DNS Servers** (4.1.5; activates if any listed server is in use, 5.0)
12. **Audio output** in use (headphones or another output)
13. **Mounted drive/volume**
14. **CPU utilization** threshold (4.1.4)
15. **Idle Time** threshold (4.1.5)
16. **Schedule** (days + start/stop time; issue Amphetamine #27 shows plist keys `Days`, `StartTime`, `StopTime`, `TypeIDs`)

Not present in 5.x but in Amphetamine 6 per its README: meeting in progress, Low Power Mode, number of displays, sound playing, camera or microphone in use, Focus filter, activity in a folder, signal from a script, network traffic, remote session, and **All of / Any of** groups.

### 1.4 Closed-Display Mode (CDM), the Enhancer, Process Discovery and PowerProtect

**History and mechanism**
- CDM arrived in 5.0 (2020-02-20): "Keep your MacBook awake while its display/lid is closed". Before 5.0 the KB said lid-closed operation outside Apple's requirements "has never been supported".
- How it worked on Intel, from the developer's own sample `x74353/CDMManager-Sample` ("Enable Closed-Display Mode on your Mac Without Meeting Apple's Requirements", credit to Phil Dennis-Jordan): open `IOPMrootDomain` and call `IOConnectCallScalarMethod(..., kPMSetClamshellSleepState, {1 or 0})`; `applicationWillTerminate` reverts it. https://github.com/x74353/CDMManager-Sample
- A HN commenter who built a similar tool notes "the clamshell state tends to reset upon gaining/losing AC power" (https://news.ycombinator.com/item?id=35176477).
- 5.2 (2021-04): "Amphetamine will now auto-end closed-display mode sessions under certain conditions" and a "new dialog for failed closed-display mode sessions". 5.2.1: "only some Macs experience this issue" (power source change during a CDM session), so a preference to disable the failure dialog was added.
- 5.3 (2023-08-24), Apple Silicon: "Apple changed the way Closed-Display Mode works on Apple Silicon Macs. In Amphetamine versions prior to 5.3, Closed-Display Mode on Apple Silicon Macs would fail if you connected/disconnected your Mac from an external power source." 5.3 required "installation of a script that Amphetamine will run whenever a Closed-Display Mode session starts/ends" and "admin user authentication (Touch ID, Apple Watch, etc.)" each session, with a Skip option that leaves the power-change failure in place.
- 5.3 also: "Amphetamine 5.3 will force the built-in display on MacBooks to sleep when folded closed. This is done to prevent display burn-in." The developer later removed this forced display sleep (issue Amphetamine #1, his comment 2023-12-21: he had added it because the display "did not ever sleep" with the script, then realized the cause was different). Since then users report the internal display stays lit with the lid closed (Section 2, theme G).
- 5.3.1/5.3.2 (2023-11): **Power Protect**, credited to community members "Pitor and Joe": a separate download that installs a script plus a sudoers file so the script runs without authentication. "Only needed/available on Apple Silicon Mac laptops." When starting CDM on Apple Silicon, Amphetamine offers "Learn More" pointing to the install page. Uninstall via menu > Feedback & Support > Uninstall Scripts...

**What Power Protect (5.x) actually installs** (https://github.com/x74353/Amphetamine-Power-Protect README; issue #6 and #3):
- `~/Library/Application Scripts/com.if.Amphetamine/powerProtect.scpt`
- `/private/etc/sudoers.d/amphetamine_powerProtect` containing
  `Cmnd_Alias PMSET_AMPHETAMINE= /usr/bin/pmset -a disablesleep 1, /usr/bin/pmset -a disablesleep 0` and `%admin ALL=(ALL) NOPASSWD: PMSET_AMPHETAMINE`.
- So on Apple Silicon, CDM is `pmset -a disablesleep 1` during the session and `0` at the end. Because it is `%admin`, **standard (non-admin) users get "Power Protect Failure"** (Power-Protect issues #3, #6; workaround: edit sudoers).
- README: "Apple won't allow Amphetamine to directly install the script and configuration file needed."
- Race bug documented with a TLA+-checked fix proposal: the script writes by call name not by current state, so a late `disable` can leave a running session with `SleepDisabled = 0`; and `SleepDisabled = 1` survives a shutdown (Power-Protect issue #13, 2026-11-10).
- Timed sessions without an external display drop `disablesleep` back to 0 about 70 s after start (Amphetamine issue #19).
- CDM not re-enabled when replacing an active session (Enhancer issue #46).
- On macOS 27 the script runs every 5 s even with no session, flashing the ScriptMonitor gear in the menu bar and shifting other menu bar icons (Amphetamine issue #28, 2026-12-09; same flashing reported for Process Discovery, Expanded-Process-Detection #1).
- Possible black-screen-on-wake from deep sleep on Tahoe with disablesleep toggling (issue #16, reporter labels it inference).

**PowerProtect for Amphetamine 6** (release notes, 2026-12-09): installs `Amphetamine PowerProtect.app` in `/Library/Application Support/Amphetamine/PowerProtect.noindex/` and a LaunchDaemon `/Library/LaunchDaemons/com.if.Amphetamine.PowerProtect.plist`; it runs as root, "About once a second it checks whether the genuine Amphetamine app (verified by its code signature) is holding a power assertion named 'Amphetamine PowerProtect'. While it is, it runs `pmset -a disablesleep 1`. When it isn't, it runs `pmset -a disablesleep 0`." Apple silicon, macOS 27 only. This is a state-based design that addresses the issue #13 race.

**Amphetamine Enhancer** (https://github.com/x74353/Amphetamine-Enhancer, 1,163 stars, last push 2020-07-06, 44 issues):
- Requires Amphetamine 5.0. Adds (1) "a fail-safe for the closed-display mode feature" and (2) "the ability to use all running processes with Triggers and app-based sessions".
- Fail-safe implementation: LaunchAgent every 10 s runs `amphetamine-enhancer-cdmManager.sh`; if `defaults read com.if.Amphetamine cdmEnabled` is 1 but Amphetamine is not running, or no Amphetamine assertion exists, it opens a bundled `CDMManager.app` to revert clamshell sleep and writes `cdmEnabled false`.
- All-processes implementation: LaunchAgent runs `ps ax -c` and writes `ProcessList.txt` into Amphetamine's sandbox container (`~/Library/Containers/com.if.Amphetamine/Data/Library/Application Support/Amphetamine/Processes/`), toggling a sentinel file `Processes.amphetamine` because Amphetamine "does not always pick up file content changes".
- Intel-only binary; never rebuilt for Apple Silicon (issues #10, #17, #22, #43, #44; #43: "macOS 27 will no longer support Intel based apps via Rosetta"). The "Closed-Display Mode Fail-Safe" enhancement does not appear on M2 Macs (#25, #27).
- In 5.3 the process feature moved into Amphetamine as **Process Discovery** (install a script from the While App Is Running (?) button). Standalone repo: Amphetamine-Expanded-Process-Detection (script `processDiscovery.scpt` into `~/Library/Application Scripts/com.if.Amphetamine/`, requires 5.3+).

### 1.5 Drive Alive
- "Keep your drive awake with Drive Alive" (description). Introduced in 4.x; details shown in the menu (4.1.6, 4.2 notes). KB article list shows no dedicated page. Implementation **[unverified]**; one review says it "seems to continuously write to my iMac internal fusion drive" (gb review 10573252583, 2023-11-11), and Amphetamine 6 README says it "Helps keep external and network drives from sleeping".
- Bug: stops after some days, needs reboot (issue Amphetamine #14, M4 Mac mini, 15.7.3).
- Request: start a Drive-Alive-only session by hotkey or app trigger (ca review 12992029592).

### 1.6 Mouse cursor, screen lock, screen saver
- "Move the mouse cursor after a period of inactivity (macOS 10.14+)" (5.0), configurable interval ("move the cursor every 1 minute after 1 minute of inactivity", Reddit 1iyul7l). 5.1.1 removed a 30-second minimum.
- Broken on macOS 27.2: "ignores the time period set and moves every single second, making the Mac totally uncontrollable" (issue #24).
- Request: pause mouse movement during meetings or screen sharing (issue #13).
- Screen lock: "Lock your Mac's screen after a period of inactivity" (5.0) and "Lock screen immediately after display is closed" (issue #18). Implemented by sending a hardcoded virtual keycode 0x0C (Q), so it fails silently on Dvorak and other non-QWERTY layouts (issue #18).
- Screen saver: allow after a customizable inactivity period; exceptions list of apps.

### 1.7 Notifications, sounds, stats
- Session reminders deliver a notification on manual start (4.0.2+); Trigger start/end notifications configurable; manual start/stop notifications were removed in 4.0 "and there are no current plans to reintroduce it" (KB "Notifications In Amphetamine").
- Option to play a sound on session state change (4.1); custom notification sounds; sounds use the Sound Effects output device (4.2, 5.2).
- Statistics pane (4.1): live-updates during sessions, reset, disable collection (4.1.4).
- Alerts are floating windows (5.3.1); low-battery warning alert auto-dismiss considers inactivity (4.1).
- Debug Mode (5.3.1).

### 1.8 AppleScript dictionary (exact command names)
From the archived KB "AppleScript Documentation" (Amphetamine 4+; 5.0 additions marked) and the Amphetamine 6 README:
- `start new session`
- `start new session with options {duration:integer, interval:hours|minutes, displaySleepAllowed:true|false}` (5.1 fixed 0 as indefinite). Starting a new session ends any running one; Trigger sessions resume afterward if criteria still hold.
- `end session` (does not end a Trigger session)
- `allow display sleep` / `prevent display sleep`
- `allow screen saver` / `prevent screen saver` (5.0+)
- `enable closed display mode` / `disable closed display mode` (5.0+)
- `session is active` (boolean)
- `session time remaining` (seconds; 0 = indefinite, -1 = Trigger-based, -2 = app-based or until-time, -3 = no session)
- `display sleep allowed` (boolean; true when no session)
- `session is Trigger` (boolean)
- `Triggers are enabled` (boolean)
- `Drive Alive is enabled` (boolean)
- Amphetamine 6 README also lists `enable Triggers` / `disable Triggers` and `set signal`; says "Scripts written for Amphetamine 5 keep working". Whether `enable/disable Triggers` exist in 5.x **[unverified]**; the 5.x KB only documents querying Trigger status and says Triggers "must be disabled manually or via AppleScript".
- No URL scheme or CLI in 5.x: an Enhancer issue requests a CLI (#29); the KB suggests a LaunchAgent + `osascript` as a workaround for missing processes. Amphetamine 6 adds `amphetamine://start?minutes=45`, `amphetamine://end`, `amphetamine://triggers/pause?minutes=10`, `amphetamine://signal?...`.

### 1.9 Shortcuts
No Shortcuts/App Intents support is mentioned anywhere in 5.x release notes or the description. Amphetamine 6 README: "Amphetamine's actions are available as Shortcuts actions, so they work in Spotlight and with Siri too." Treat 5.x as having no Shortcuts support **[absence inferred from release notes, not from the binary]**.

### 1.10 Keyboard shortcuts
- Global "Hot key support for starting/ending sessions, enabling disabling display sleep, and more" (description); 4.2 added hot keys for toggling display sleep and screen saver.
- In-menu: Command-X ends the current session (5.0.1); arrow keys navigate the menu; Cmd-I mentioned in Apple's old store copy quoted on HN (https://news.ycombinator.com/item?id=25607483). A Reddit user reports Cmd-X not working when the menu is opened via Alfred (r/macapps 1em1irp).

### 1.11 Menu bar icon options
- Custom menu bar icons (custom session-status images, aspect ratio preserved since 4.0.3), legacy icon set (KB "Legacy Menu Bar Images"), low-opacity image mode (5.0.2), manual padding control (5.0).
- Optional session time remaining next to the icon, with seconds option (4.0.4) and 12/24-hour time.
- Left-click vs right-click behavior configurable (Quick Activation); 1-click start/end.
- Dock icon hidden by default; auto-shows while windows are open (5.0). "Hide Dock Icon is enabled by default", which strands users when the menu bar icon is hidden by the notch (ca review 13943645200).
- "Locate Amphetamine" button in the welcome flow.
- Quick Preferences submenu with colored or non-color status indicators.
- Localizations: Arabic, Dutch, English, French, German, Japanese, Korean, Portuguese, Chinese, Vietnamese (lookup API `languageCodesISO2A`).

### 1.12 Other
- Launch at Login (macOS 13+ uses the new API since 5.3; long-running bug on Ventura before 5.3; KB troubleshooting needs `lsregister -kill`).
- Must live in `/Applications` (KB repeatedly).
- Free; "No advertisements ... No tracking" (description).

---

## 2. User complaints and requests

### 2.1 Data collected
- **App Store reviews: 1,501 reviews** via the public RSS endpoint (`https://itunes.apple.com/{cc}/rss/customerreviews/page={n}/id=937984704/json`), all available pages for US (500, covering 2022-01-09 to 2026-12-02; the feed caps at 10 pages), GB 267, DE 294, CA 171, AU 144, IN 125 (2014 to 2026-12-06). Note: the endpoint was flaky (most requests returned an empty feed); retries eventually returned every page listed in each feed's `last` link.
- Ratings in that sample: 5★ 1,270, 4★ 56, 3★ 46, 2★ 31, 1★ 98. **175 reviews are 1-3★.**
- Share of 1-3★ by year: 2020 4%, 2021 2%, 2022 14%, 2023 16%, 2024 13%, 2025 13%, 2026 14% (31 of 217). The jump starts in 2022, when M1/M2 laptops and Ventura arrived and the app went 2 years without updates.
- GitHub: 26 issues on x74353/Amphetamine, 44 on Amphetamine-Enhancer, 9 on Amphetamine-Power-Protect, 3 on Expanded-Process-Detection (all read).
- Reddit: 345 submissions mentioning Amphetamine in r/macapps, r/mac, r/MacOS, r/macbookpro (via the PullPush archive API, because reddit.com and its .json endpoints returned 403 to every client tried); ~50 problem threads read, comments pulled for 6.
- Hacker News: Algolia search, ~70 mentions; complaint and competitor comments read.

**Counting method.** Theme counts below are keyword-assisted over the 175 low-rated (1-3★) reviews, then spot-checked by reading all 175. A review can fall into several themes. Treat counts as approximate (±20%).

### 2.2 Themes

Legend for "cause": **macOS** = Apple platform behavior or limitation, **App** = Amphetamine defect or design, **Both**.

#### A. Lid-closed (clamshell / Closed-Display Mode) keep-awake fails: ~44 low reviews (11 since Sep 2025), plus GitHub #1, #19, #46, PP #13, Enhancer #25/#27/#28/#36, ~15 Reddit threads
Cause: **Both.** Apple only supports lid-closed operation with power plus external display (HN 25618802: "A closed lid MacBook will sleep unless an external monitor is connected"). Amphetamine works around it with private IOKit calls (Intel) and `pmset disablesleep` (Apple Silicon); the workaround's fragility (greyed-out option on M2, races, timed-session drop) is the app's.
- "Not working with closed lid with m2 mac. Greyed out option." (DE store, 2023-03-05, review 9682467002)
- "the option to prevent sleep in clamshell mode is greyed out" (IN store, 2022-12-06, review 9369143468)
- "it stopped working for the use case of having the macbook shut and running, which worked perfectly before Tahoe" (r/MacOS, https://www.reddit.com/r/MacOS/comments/1odfa8s/amphetamine_alternative/nkva9ld/)
- Recurring confusion: users think the app keeps the Mac awake with the lid closed by default, or think it can't. Reddit 2019 quote of the KB: "This feature has never been supported" (https://www.reddit.com/r/MacOS/comments/e7ifol/).

#### B. Session dies or display goes black when power is connected or disconnected: ~13 low reviews, plus Enhancer #28, Reddit suc5ik, 11q09f8, 1n07x34
Cause: **macOS** (Apple Silicon re-evaluates clamshell state on power change) made worse by **App** (Power Protect is a separate, admin-only, racy add-on).
- "Amphetamine app fails when adapter plugged out" (US, 2022-11-25, review 9327781815)
- "once I connect the power back, and disconnect the power, then the started session stopped" (US, 2023-03-23, review 9744815831)
- "When I plug in my charger, the application ends the session, turning the external display off that causes me leave ongoing meetings" (https://www.reddit.com/r/mac/comments/suc5ik/screen_turning_off_amphetamine/)

#### C. Menu flashes and closes, menu bar icon missing, app will not open: ~39 low reviews (13 since Sep 2025), GitHub #20, #22, #26
Cause: **App** (5.3.2 not updated for Sonoma/Sequoia/Tahoe/27 menu-bar and activation changes; hidden Dock icon by default strands users) with **macOS** contributions (notch hiding status items; GitHub #22 commenters say the icon reappeared after updating to macOS 27.2).
- "The app menu quickly flashes and goes away before a selection can be make." (US, 2025-10-03, review 13219877860)
- "no icon appears in the menu bar. Since 'Hide Dock Icon' is enabled by default, there's no way to access the app." (CA, 2026-04-10, review 13943645200)
- Root-cause hint from a 5★ reviewer: on Tahoe the "status menu dismisses immediately if another application is frontmost" (US, 2026-09-01, review 14498199407). GitHub #26: after opening the menu, Amphetamine re-activates the previously frontmost app every ~2 s on macOS 27.2.

#### D. Broke after a macOS update (version named): ~55 low reviews (19 since Sep 2025)
Cause: **App** (no updates since 2023-11) triggered by **macOS** changes. Versions named: High Sierra, Mojave, Catalina, Big Sur, Monterey, Ventura, Sonoma, Sequoia, Tahoe (26), and macOS 27 (reviewers call it "Golden Gate").
- "Ever since updating my computer to macOS Golden Gate 27 Amphetamine no longer works." (US, 2026-10-08, review 14644180279)
- "Not working on OS 26 (Tahoe 26.0)" (US, 2025-09-23, review 13175322074)
- "Cursor movement no longer works, and ignores the time period between movements, moving every second instead." (GB, 2026-10-27, review 14717126088)

#### E. Abandoned: no updates, no support, dead support site: ~31 low reviews (17 since Sep 2025)
Cause: **App/developer.**
- "The last update was 3 years ago, and when I try to go to the support page I get an alert that says the link couldn't be found." (US, 2026-11-11, review 14777456154)
- "Try to contact support, can't because there's literally no way to create a password for site." (US, 2026-06-26, review 14228849295)
- "Fix support links so I can coffee you for this" (5★, US, 2026-10-31, review 14735645952)

#### F. Launch at login broken: ~12 low reviews (mostly Ventura, 2022-2023), Enhancer #32 (9 comments)
Cause: **App** (fixed in 5.3 by adopting SMAppService-era API, per 5.3 notes) after a **macOS** 13 API change.
- "It won't launch at login ... Ever since maybe Ventura?" (US, 2023-01-07, review 9482647490)
- "The start at login option gets disabled everytime my machine reboots." (https://github.com/x74353/Amphetamine-Enhancer/issues/32)

#### G. Internal display or keyboard backlight stays on with the lid closed (heat, burn-in, ghosting): ~5 low reviews, GitHub #1 (9 comments, 2023-2026), Reddit 1ija8h6, 1dbon16, 1v359lg, HN 48083923
Cause: **Both.** With `disablesleep`, macOS keeps the panel lit; the app removed its forced display sleep after 5.3.
- "My display got burn-in from heat while the lid was closed." (IN, 2024-11-26, review 11993760744)
- "I can't find a way to make the display off immediately as soon as the lid is closed." (https://github.com/x74353/Amphetamine/issues/1)
- "It totally messes up battery life (and display longevity)." (same issue, std-move, 2026-03-19)
- Third-party fixes appeared in Dec 2026: "Melatonin" (sets brightness to 0 on lid close) and "Lid Display Sleep" helper, both posted in issue #1.

#### H. Mac will not sleep afterwards, battery drain, leftover script/sudoers: ~7 low reviews, PP #7, Reddit 17xudsl, 1oa01xu
Cause: **App** (persistent `SleepDisabled=1` survives quit, uninstall, shutdown; uninstall does not remove the script or sudoers file).
- "Even after deleting the app, the script it made me download keeps my Mac awake" (US, 2023-10-23, review 10508606903)
- "I uninstalled Amphetamine and now my Mac does not go to sleep when I close the lid." (https://www.reddit.com/r/mac/comments/17xudsl/)
- "Anyone know how to delte this damn annoying script" (GB, 2023-10-09, review 10457003543)

#### I. Side effects on start/end: external displays blink black, Wi-Fi/Bluetooth drop, logout, restart: ~15 low reviews, GitHub #10, #23, Reddit ur25x2, 1hip9xd
Cause: **Both**; 5.3.1 notes admit "an issue where Amphetamine causes a Mac to sleep, disconnect from external displays and/or WiFi, or create a 'flash' on external displays".
- "whenever I start or end a session my external displays will go black for about 30 seconds" (https://www.reddit.com/r/macbookpro/comments/ur25x2/issue_with_amphetamine/)
- "When in clam mode it logs me out when I turn it on." (US, 2022-07-20, review 8895740975)
- Feature request: a "Do nothing" session end that does not reset display assertions (GitHub #23).

#### J. Triggers broken or unreliable: ~6 low reviews, GitHub #17, #27, Expanded-Process-Detection #4, Enhancer #30, #36
Cause: **App.**
- "with the latest release 5.3 ... The triggers still no longer work" (US, 2023-09-05, review 10336426028)
- Schedule trigger off by one weekday with Monday-first locale (GitHub #27); process trigger never ends after process quits (EPD #4).

#### K. CPU, memory, crashes: ~10 low reviews, GitHub #25, Enhancer #34
Cause: **App.**
- "Uses 100% of CPU" (GB, 2020-12-27, review 6800412155)
- `EXC_BAD_ACCESS` double release in `-[AmphValues isRemoteUserConnected]` during idle check (GitHub #25).

#### L. Too complicated: 2-3 low reviews, Reddit 11bv3v3, 1lec1fo; HN 48199209
Cause: **App design.**
- "I couldn't even get past the concept of a 'session', which was never explained." (US, 2026-06-19, review 14203363452)
- "Amphetamine has this feature but it's buried 3 menus deep" (Awayke author, https://news.ycombinator.com/item?id=48199209)

#### M. Distribution: App Store only, no DMG/Homebrew; corporate IT blocks the store or the name
Cause: **App/developer choice** (sandbox + store distribution, Section 3).
- "App Store is blocked on my dev machine (corp)" (https://www.reddit.com/r/macapps/comments/1x0hwyg/)
- "IT blocks the keyword 'Amphetamine' because it's a drug." (4★, US, 2025-05-28, review 12710054624)
- Requests for DMG/brew: GitHub Amphetamine #3, Enhancer #5, #18, #40; review 4034274824 ("I wish that it could be installed using Homebrew!").

#### N. Admin-only / privilege friction for Power Protect: PP #3, #6 (10 comments), #1, #2, #5
Cause: **App** (sudoers grants `%admin` only; installer version-check bugs).
- "Not being admin in a session is a security decision; one shouldn't have to grant admin privileges to a user just to fix this." (https://github.com/x74353/Amphetamine-Power-Protect/issues/6)
- One commenter switched to Lungo (Setapp) after this (same thread, 2026-11-29).

### 2.3 Feature requests (from 4-5★ reviews, GitHub, Reddit)
- Turn the internal display off immediately on lid close while staying awake (GitHub #1, multiple; Reddit 1ija8h6).
- Temperature / thermal cutoff when in a bag: "allow us to set a max temperature for it to shut off" (4★ US 2025-08-01, review 12964484426). Bag-safety via timeouts is praised on HN (50216006).
- Trigger on media "now playing" (review 6972153945; Enhancer #26), browser tab/URL open (Enhancer #15; review 10633793304), Focus mode (review 8307761080; GitHub #8), GPU utilization (Enhancer #24), network/disk activity (Enhancer #33), fan speed (GitHub #2), process by PID (GitHub #15), lid-close timeout ("keep awake 10 minutes after lid close, then sleep", Enhancer #35).
- CLI / scripting from shell (Enhancer #29, #8).
- Pause mouse movement during meetings/screen share (GitHub #13).
- Control Low Power Mode per app (review 14779919185).
- Import/export or sync settings across Macs (review 2961931643; Enhancer #7).
- Lock screen on lid close without sleep (Enhancer #11).
- Drive Alive as its own session and hotkey (review 12992029592).
- Clear "is anything keeping my Mac awake / force normal" status (review 13718270870).
- Standard-user support, DMG/Homebrew, a non-drug name.

### 2.4 What users praise (keep)
Free with no ads or tracking, triggers depth, Drive Alive ("Disk Not Ejected Properly" fixes, review 14100697692), session extension, battery-low auto-end, display-sleep-while-awake for media servers, timeouts with warnings for backpack use (HN 50216006).

---

## 3. Why the App Store sandbox limits Amphetamine (and why the Enhancer, scripts and PowerProtect exist)

From the developer's own text:
- Enhancer README: "Amphetamine itself is a sandboxed app. All apps distributed through the Mac App Store are sandboxed ... Getting a list of every app and process running on your Mac is something a sandboxed app can't do. That's where Amphetamine Enhancer comes in." He keeps the App Store for distribution because he lacks budget for hosting and because store ranking drives growth.
- Expanded Process Detection README: "macOS security restrictions prevent Amphetamine from doing some things out-of-the-box, such as being able to see all processes running on your Mac."
- Power Protect README: "Apple won't allow Amphetamine to directly install the script and configuration file needed to avoid issues with Closed-Display Mode."

Mechanics the sandbox forces (from the code and file paths read):
- Out-of-sandbox work runs as **user scripts in `~/Library/Application Scripts/com.if.Amphetamine/`** (that folder is the sandbox's sanctioned location for user-installed scripts, run via NSUserScriptTask **[from Apple platform knowledge, not re-read for this report]**). Each run shows the macOS ScriptMonitor gear in the menu bar, which users hate (GitHub #28, EPD #1).
- Root actions (`pmset -a disablesleep`) need either an auth prompt every session (5.3) or a **sudoers.d drop-in** installed by a separate package (5.3.1+), which only covers `%admin`.
- A separate notarized, non-sandboxed helper (Enhancer) communicated by writing files into Amphetamine's container and toggling sentinel files.
- Amphetamine 6 replaces the sudoers hack with a root LaunchDaemon helper that verifies the caller by code signature and watches a named assertion (PowerProtect 6 release notes), still shipped separately from the store app.
- Other store constraints visible in history: "Reverts default behavior to left-click opens Amphetamine's menu, per Apple's requirements" (4.1.5); Apple threatened removal under guideline 1.4.3 for the name and pill icon in Dec 2020 and reversed on 2021-01-02 (SaveAmphetamine README; HN 25617601, 25618245).

Implication for a non-store, open-source competitor: a Developer ID app can ship a single signed package with an SMAppService-registered privileged helper (as Awayke describes: "a one-time SMAppService helper so pmset runs as root silently after the first approval", HN 48199209), see all processes directly, offer a CLI and URL scheme, install via Homebrew, and avoid the script-gear flicker.

---

## 4. Additional context

### 4.1 macOS-limitation vs app-defect summary
| Complaint | macOS limitation | App defect |
|---|---|---|
| Lid closed on battery without display sleeps | Yes (Apple clamshell rules) | Workaround fragile, M2 greyed out |
| Power connect/disconnect breaks CDM | Yes (Apple Silicon re-evaluates) | Power Protect separate, racy, admin-only |
| Internal display stays lit lid-closed | Partly (`disablesleep` side effect) | No display-off on lid close |
| Menu flashes / icon missing | Notch and Tahoe status-item changes | No update since 2023 |
| Launch at login | API changed in 13 | Fixed in 5.3 |
| Cursor every second on 27.2 | Possibly API change | Unfixed |
| Screen lock fails on Dvorak | No | Hardcoded keycode |
| Can't see CLI processes | Sandbox | Needs script |
| Won't sleep after uninstall | No | Leaves `SleepDisabled=1`, scripts |

### 4.2 Users' workaround commands seen repeatedly
`sudo pmset -a disablesleep 1/0`, `pmset displaysleepnow`, `pmset -g assertions`, `caffeinate -d`, editing `/etc/sudoers.d/amphetamine_PowerProtect`.

### 4.3 Competitors and alternatives named in the sources
- Built-in `caffeinate` (many HN/Reddit replies); KeepingYouAwake (URL-scheme actions praised, r/MacOS 14f67mj); Lungo (Setapp); Caffeine; Owly; Stay Awake (App Store id6736730576, author self-promo).
- 2026 agent-focused, lid-closed tools: Modafinil (https://github.com/narcotic-sh/modafinil, HN 48080675), Adrafinil (HN 48702632), Awayke (HN 48199209), caffeinate-plus (https://github.com/clashman/caffeinate-plus, HN 50213717), Lidless (r/macapps 1ugs2bk), Let It Brew (r/MacOS 1w1q4fi), goguma, reminal, Glowix (Zoom-aware), Melatonin (display-off helper, Amphetamine issue #1).
- Stars and installs of these were not checked **[unverified]**.

### 4.4 Gaps and caveats
- AppleScript names come from the developer's KB (archived), not from the app's `.sdef`; Amphetamine was not installed on this machine, so the dictionary was not dumped. Check with `sdef /Applications/Amphetamine.app` before relying on rarely used terms.
- Reddit thread bodies for posts later removed by moderators (several 2026 r/macapps posts show "[removed]") could not be read.
- KB articles "Getting Started With Triggers" and "Controlling Amphetamine with Alfred" had no Wayback snapshot; "About Amphetamine Enhancer" snapshot was corrupt.
- Theme counts are approximate (Section 2.1).

# Open-source keep-awake repos: issues, PRs and implementation lessons for Wide Awake

Research date: 2026-12-10. Read with `gh` (issue and PR lists for 34 repos, then bodies and comments of ~250 top items by reactions×2 + comments), plus READMEs. Only items not already in `amphetamine.md` or `alternatives.md` are listed as new. Quotes are from text I read; paraphrase is marked as such by not using quotes.

Headline: the lid-closed space exploded in 2026 (at least 40 repos found doing `pmset disablesleep`, most created May to Nov 2026). The most-starred new one, **krishhgg/Insomnia (2,244 stars, created 2026-09-14)**, already outranks Amphetamine-Enhancer. The issue trackers of Insomnia, Lidless, keepresso, adrafinil and Sleepless are effectively a free design review of exactly the lid-closed helper Wide Awake plans to build.

---

## 1. Repo table

Stars and last push from `gh repo view` on 2026-12-10. "Lid approach" from the README or the code paths quoted in issues.

| Repo | Stars | Last push | License | Lid-closed approach |
|---|---|---|---|---|
| vorssaint/vorssaint-utils | 38,334 | 2026-12-06 | GPL-3.0 | Menu bar toolkit with a Keep Awake module; "Keep going with the lid closed" runs `pmset disablesleep` ([#4370](https://github.com/vorssaint/vorssaint-utils/issues/4370), [#4623](https://github.com/vorssaint/vorssaint-utils/issues/4623)) |
| newmarcel/KeepingYouAwake | 7,104 | 2026-08-15 | MIT | None (`caffeinate -di`) |
| krishhgg/Insomnia | 2,244 | 2026-11-14 | MIT | sudoers rule `/etc/sudoers.d/insomnia` for `pmset -a disablesleep 0/1`, plus a recovery LaunchAgent "backstop"; lid actions (dim, mute, freeze apps, Low Power Mode) |
| x74353/Amphetamine-Enhancer | 1,163 | 2020-07-06 | MIT | Intel IOKit clamshell call via CDMManager.app, LaunchAgent fail-safe |
| integralpro/nosleep | 883 | 2024-06-25 | GPL-2.0 | Kernel extension (deprecated) |
| eonpatapon/gnome-shell-extension-caffeine | 813 | 2026-11-11 | GPL-2.0 | Linux: GNOME session inhibitor |
| domzilla/Caffeine | 797 | 2026-10-13 | MIT | None; open PRs [#19](https://github.com/domzilla/Caffeine/pull/19) and [#20](https://github.com/domzilla/Caffeine/pull/20) propose it |
| kageroumado/adrafinil | 537 | 2026-12-01 | MIT | Privileged helper over XPC, driven by agent hooks; thermal cutout |
| fuji-mak/Capsomnia | 460 | 2026-12-07 | MIT | Caps Lock is the switch; signed native helper run through a narrow passwordless sudoers rule, pkg installer, LaunchAgent; in homebrew/cask |
| bhaller/Jiggler | 333 | 2025-12-09 | GPL-3.0 | None (activity simulation) |
| wakepy/wakepy | 266 | 2026-11-04 | MIT | None (Python library; `caffeinate` on macOS) |
| Pama-Lee/MacMiniMode | 210 | 2026-10-11 | MIT | pkg-installed root daemon; follows the power adapter; backlight off on lid close; CLI `macminimode on/off/auto` |
| sorkila/lockpaw | 197 | 2026-12-09 | MIT | Screen cover; optional `LockpawHelper` LaunchDaemon registered with SMAppService |
| nghialuong/Lidless | 191 | 2026-08-06 | MIT | SMAppService LaunchDaemon + XPC with code-signing requirement; 90 s watchdog |
| gyorgysh/keepresso | 171 | 2026-12-08 | GPL-3.0 | "Administrator helper" plus a fallback watchdog; fan boost, thermal guard, 0% brightness lid policy, automation leases |
| narcotic-sh/modafinil | 156 | 2026-06-17 | MIT | Privileged helper (App Background Activity approval), universal binary, macOS 13+ |
| Aboudjem/Sleepless | 143 | 2026-06-03 | MIT | sudoers `NOPASSWD: /usr/bin/pmset -a disablesleep 0, ... 1`; reads flag back |
| lvillani/chai | 127 | 2026-10-31 | GPL-3.0 | None |
| noahelhadedy/double-shot | 120 | 2026-11-01 | MIT | sudoers `/etc/sudoers.d/doubleshot`; agent detection |
| mbenoukaiss/clapet | 108 | 2025-02-04 | GPL-3.0 | sudoers for `pmset` |
| QianYushi/turnintoserver | 107 | 2026-08-19 | none | sudoers `/etc/sudoers.d/turnintoserver`; built-in brightness to 0 |
| daemonphantom/Awayke | 99 | 2026-11-05 | MIT | SMAppService privileged helper over XPC |
| TY-teo/StayAwake | 77 | 2026-06-01 | MIT | Admin prompt per use, or a scoped sudoers rule for the two pmset commands |
| delef/ClamDown | 66 | 2026-11-29 | Apache-2.0 | Root helper with watchdog; drives the fans while the lid is closed; locks on close |
| s3onghyun/bulchimbeon | 64 | 2026-12-02 | MIT | Admin approval per lid-closed watch, no installed root helper; 5 s watchdog |
| demiaochen/caffeinate-disablesleep | 60 | 2026-10-10 | MIT | sudoers + `caffeinate -disu` |
| ruban-24/letitbrew | 25 | 2026-12-10 | Apache-2.0 | Privileged component (README mentions it; mechanism not checked) |
| sunknudsen/wakeful | 9 | 2025-11-20 | MIT | None; CLI that sends SIGINT to child processes before a manual sleep |
| duongdev/wakeful | 4 | 2026-12-01 | MIT | Helper + fail-safe agent (ADR 0001); Shortcuts, CLI, URL scheme, 11 languages |
| dbuskariol/vigil | 3 | 2026-12-01 | MIT | One-time "Approve All" helper; CLI `vigil lid-awake on --duration 2h --battery-floor 20` |
| aerb/wakeful | 0 | 2026-10-25 | MIT | sudoers + LaunchAgent watchdog that reads a `lid-session.json` written before the flag is set |
| WhyNotHugo/caffeine-ng (Codeberg) | 37 | 2026-07-31 | GPL-3.0 | Linux tray app |

Excluded from the table though they matched searches: alexanderepstein/Sandman (514, a sleep-time reminder, not keep-awake), arkane-systems/mousejiggler (Windows), Insomnia API-client repos. About 30 more single-digit-star `pmset disablesleep` toggles exist (search output in `oss/all_repos.json`).

Distribution of lid mechanisms among the 2026 tools: sudoers drop-in (Insomnia, Sleepless, double-shot, clapet, turnintoserver, Capsomnia, StayAwake, caffeinate-disablesleep, aerb/wakeful) versus SMAppService/root daemon (Lidless, Awayke, lockpaw, modafinil, adrafinil, MacMiniMode, ClamDown, duongdev/wakeful). clapet's maintainer filed "Mention macOS updates may reset sudoers file" ([clapet#10](https://github.com/mbenoukaiss/clapet/issues/10)), one more reason to prefer SMAppService.

---

## 2. Ranked new ideas and lessons

Ranking = how directly it changes Wide Awake's lid-mode helper, sessions, or CLI, weighted by how many independent places raised it. "Places" counts distinct issues/PRs/READMEs across repos.

### 1. Ending a session with the lid closed must actively sleep the Mac (places: 6)
`disablesleep 0` does not make macOS re-evaluate the closed lid, so a Mac whose session ends while shut stays awake until the lid opens or idle sleep fires, which any other app's assertion can block for hours.
- Insomnia [#61](https://github.com/krishhgg/Insomnia/pull/61): "macOS asks for a closed lid's sleep once, when the lid closes. During a session, `disablesleep 1` refuses it. `disablesleep 0` does not make macOS ask again (xnu `IOPMrootDomain.cpp`, `kPowerEventUserDisabledSleep`)." Fix: call `IOPMSleepSystem` after a timer, battery-floor or thermal end if the lid is closed and `AppleClamshellCausesSleep` is true; retry every 30 s if refused; skip when an external display drives clamshell. A comment cites #94: Mac "stayed awake for about five hours until the lid opened" (75% to 25%).
- Landed in Insomnia [#150](https://github.com/krishhgg/Insomnia/pull/150) ("A session that ends with the lid closed now puts the Mac to sleep").
- vorssaint [#4370](https://github.com/vorssaint/vorssaint-utils/issues/4370): "Vorssaint runs `pmset disablesleep 0` but never asks the Mac to sleep. The Mac stays awake on battery".
- modafinil PR [#6](https://github.com/narcotic-sh/modafinil/pull/6): "put a closed-lid Mac to sleep immediately after restoring normal sleep behavior".
- MacMiniMode README: "If the lid is already closed, the Mac sleeps right away."
- adrafinil PR [#33](https://github.com/kageroumado/adrafinil/pull/33) uses the same "lid closed and no external display" decider (`CutoutSleepDecider`).
- Wide Awake: every non-user end (timer, battery floor, thermal, unplug, helper watchdog) while `AppleClamshellState` is closed and no external display is online must end with `IOPMSleepSystem`, not just the flag reset. A user-initiated stop from the menu need not (lid is open by definition) but a CLI/URL stop might be issued while shut.

### 2. `SleepDisabled` is a shared global: reconcile against the kernel, track ownership, show "on but not effective" (places: 8)
- Other software clears it: turnintoserver [#2](https://github.com/QianYushi/turnintoserver/issues/2) traced 13 drops, "间隔稳定在 9 分 53 秒 ~ 10 分 07 秒" (interval 9:53 to 10:07), to NetEase UU Remote's LaunchAgent; the reporter first blamed unplugging and publicly corrected it. App UI "只反映自己的意图、不反映内核实际状态" (shows only its intent, not the kernel state).
- keepresso PR [#57](https://github.com/gyorgysh/keepresso/pull/57): Mac slept ~10 s after Chrome Remote Desktop connected while "`pmset -g` showed `SleepDisabled 0`"; fix polls every 2 s and re-applies; 43 h lid-closed trial.
- Other software sets it: Lidless [#21](https://github.com/nghialuong/Lidless/issues/21) / [#24](https://github.com/nghialuong/Lidless/pull/24): UI stale both directions; fix reconciles on popover open, app activation, every 30 s, and reads back after every write. Maintainer: polling must run "on every tick, not only while enabled", because "the flag being turned on behind our back" is "the direction where a MacBook cooks in a bag".
- Releasing undoes others: adrafinil [#46](https://github.com/kageroumado/adrafinil/issues/46): "every agent turn that ends switches lid-closed sleep back on underneath" Amphetamine; fix reads `SleepDisabled` first and leaves it set if someone else set it.
- Uninstall must read the live flag: Insomnia [#176](https://github.com/krishhgg/Insomnia/issues/176) (journal said clean, flag still 1, sudoers removed, "nothing on the system will mention it").
- Amphetamine's own open PR [#21](https://github.com/x74353/Amphetamine/pull/21) "Verify Power Protect changes against the actual pmset state".
- Sleepless README: "reads it back, so the menu bar never lies".
- Wide Awake: helper stores "we set it at T" separately from the observed value; reconcile loop (≤2-5 s while a lid session runs, slower otherwise); three UI states (off / on / requested-but-not-effective, naming the cause if known); never clear a flag it didn't set; the diagnostics window should flag "SleepDisabled=1, not set by Wide Awake".

### 3. "Unknown" must be representable; parsing `pmset` is fragile (places: 5)
- Lidless #21 maintainer: "three paths turned a failure into a confident 'off'": `Shell.capture` ignored non-zero exit, the parser returned false for output without the flag, and the XPC reply was a plain `Bool`.
- ClamDown [#2](https://github.com/delef/ClamDown/issues/2): on a Mac where `disablesleep` was never set, `pmset -g` prints no `SleepDisabled` line, so every Turn On failed with "pmset did not report the sleep setting".
- Insomnia [#69](https://github.com/krishhgg/Insomnia/issues/69): Low Power Mode parsing expected `lowpowermode`, macOS 26.7.1 prints `powermode`.
- Sleepless [#3](https://github.com/Aboudjem/Sleepless/issues/3): battery floor "fails open when `pmset -g batt` is unparseable" (defaults `percent = 100`) and toggle detection is "English-locale-fragile".
- Capsomnia [#144](https://github.com/fuji-mak/Capsomnia/issues/144): `Process.waitUntilExit()` reading pmset on the main thread nested run loops until the app hung (11,758 Mach ports, ~946 MB).
- Wide Awake: read state through IOKit/IOPS APIs, not text; where `pmset` is unavoidable treat missing as "unset = 0", failures as unknown, run it off the main thread, and fail closed (unknown battery means no lid session).

### 4. Privileged helper security and packaging details (places: 6)
- Verify the XPC peer by audit token, not PID: modafinil [#4](https://github.com/narcotic-sh/modafinil/issues/4) ("Privileged helper validates XPC clients by PID (racy)"), fixed with `setConnectionCodeSigningRequirement`. Lidless [#27](https://github.com/nghialuong/Lidless/pull/27): any process can connect to an SMAppService daemon's Mach service; requirement must combine `identifier`, `anchor apple generic` and `certificate leaf[subject.OU]`, each closing a hole the others leave; Debug and Release helpers each demand their own app.
- Helper needs an embedded Info.plist: Lidless [#17](https://github.com/nghialuong/Lidless/pull/17): without `CREATE_INFOPLIST_SECTION_IN_BINARY` the daemon had no code identity and launchd refused it ("EX_CONFIG"); the XPC call got neither reply nor error, so the toggle silently did nothing. Fix added XPC timeouts, re-registration after app update, and a one-click Reinstall Helper.
- Unauthenticated channels may only turn things off: Lidless [#36](https://github.com/nghialuong/Lidless/pull/36) CLI uses a distributed notification for `off` only, "there is no `on`" because it "carries no sender identity". Insomnia [#133](https://github.com/krishhgg/Insomnia/issues/133) notes a URL scheme lets "a web page after the browser's 'open Insomnia?' prompt" start sessions. Wide Awake's URL scheme/CLI starting a lid session needs a decision: require the app's confirmation or cap duration.
- Crash in XPC error handlers under Swift 6 actor isolation: adrafinil [#12](https://github.com/kageroumado/adrafinil/pull/12) (mark `remoteObjectProxyWithErrorHandler` closures `@Sendable`).
- Login Items shows developer name unless the LaunchAgent plist has `AssociatedBundleIdentifiers`: Capsomnia [#29](https://github.com/fuji-mak/Capsomnia/issues/29); Insomnia [#154](https://github.com/krishhgg/Insomnia/pull/154) replaced a shell-script agent so Login Items "shows Insomnia, not an unnamed shell script".

### 5. Watchdog semantics: leases, late async success, and "Quit" that confirms (places: 9)
- Late success race: keepresso PR [#51](https://github.com/gyorgysh/keepresso/pull/51): "A late success can then leave the sleep override active after brewing has stopped"; fix rechecks demand before and after the helper call. Lidless #24 uses monotonic read/mutation tokens: "A write's success reply is a claim, not a reading."
- Lease designs: adrafinil PR [#10](https://github.com/kageroumado/adrafinil/pull/10) (15 s lease, 5 s renewal) was rejected because "The lease is never re[newed]" as shipped, a reminder to test expiry on hardware. Sleepless PR [#12](https://github.com/Aboudjem/Sleepless/pull/12): "45-second boot-scoped lease, 10-second renewal", "The watchdog never enables keep-awake". Lidless PR [#33](https://github.com/nghialuong/Lidless/pull/33): watchdog "rebuilt on uptime", "a failed enable falls back to disabled sleep (fail closed)".
- Quit must not silently leave it on: Sleepless [#8](https://github.com/Aboudjem/Sleepless/issues/8) ("quitting while ON leaves disablesleep=1 with no watchdog"); MacMiniMode PR [#2](https://github.com/Pama-Lee/MacMiniMode/pull/2): Quit becomes "Quit and Allow Sleep", waits until `SleepDisabled` is false, and cancels termination with an error if not confirmed within 5 s. keepresso PR [#21](https://github.com/gyorgysh/keepresso/pull/21): only an explicitly labeled persistent override may survive quit.
- A hung app ignores SIGTERM when handled on the main queue (Sleepless PR [#16](https://github.com/Aboudjem/Sleepless/pull/16)); watchdog must not depend on the app's main thread.
- aerb/wakeful README: write `lid-session.json` (pid, expiry) "before setting the flag" so a crash between the two is recoverable.
- demiaochen #2: lid setting "does not come back after a reboot. That is deliberate."
- Wide Awake: Amphetamine 6's state-based root daemon (holds flag only while a signed app holds a named assertion) is the shape most of these converge on; add an uptime-based lease, fail-closed writes with read-back, and a confirming Quit.

### 6. Thermal cutoff: `thermalState` is too late, single readings are too twitchy (places: 8)
- Lidless [#34](https://github.com/nghialuong/Lidless/issues/34): 75 min lid-closed on battery, "chassis was very hot", but `ProcessInfo.thermalState` never left nominal; `pmset -g therm` "No thermal warning level has been recorded"; Apple defines `.serious` as "Fans are running at maximum speed". Fans read 2,320/2,505 rpm against a 7,826 max.
- Sleepless PR [#17](https://github.com/Aboudjem/Sleepless/pull/17): SoC limit 60-95 °C, default 80, "mean of the hottest 60% of die sensors, read without root from the PMU `tdie` sensors via private IOKit HID, with AppleSMC as fallback"; only measured on M4 Pro.
- adrafinil [#45](https://github.com/kageroumado/adrafinil/issues/45): cutout fired on the first reading after lid close because busy Macs already sit above 80 °C; in one month "27 lid-closed stretches ended in `thermalCutout`". Fix: four consecutive readings (~45 s).
- double-shot PR [#2](https://github.com/noahelhadedy/double-shot/pull/2): a heat/battery cutoff must not be stored as the user's pause, else the panel says "Paused by you" and agents never resume; "in a bag" uses a stricter threshold.
- Insomnia PR [#151](https://github.com/krishhgg/Insomnia/pull/151): turn on Low Power Mode for heat and keep it until nominal. vorssaint [#4561](https://github.com/vorssaint/vorssaint-utils/issues/4561): switching to Low Power Mode at 90 °C took a Mac "85.7 → 54 °C in 10 minutes, no sleep".
- Insomnia [#55](https://github.com/krishhgg/Insomnia/issues/55) (5 reactions) and [#52](https://github.com/krishhgg/Insomnia/issues/52): commenter "I think it's better if it just goes to sleep for safety".
- ClamDown and keepresso [#37](https://github.com/gyorgysh/keepresso/pull/37) drive fans because "macOS keeps a closed MacBook's fans near idle even when the chip is hot" (ClamDown README); ClamDown [#7](https://github.com/delef/ClamDown/issues/7): the SMC refused fan take-over from 0 rpm "7 of 7" times.
- Wide Awake: thermal input = die temperature (debounced) plus thermal pressure; graduated response (Low Power Mode, then end + `IOPMSleepSystem`); keep cutoff reason distinct from user pause. Fan control is out of scope but is a differentiator two competitors use.

### 7. Display off on lid close: `displaysleepnow` works but has three traps (places: 9)
- Fix that works: Lidless [#31](https://github.com/nghialuong/Lidless/issues/31)/[#37](https://github.com/nghialuong/Lidless/pull/37): listen for `kIOPMMessageClamshellStateChange`, wait ~1 s, confirm `AppleClamshellState`, run `pmset displaysleepnow` (no root). Second reporter: no "Display is turned off" entry for 75 min because a browser held `NoDisplaySleepAssertion`, so idle display sleep is unreliable.
- Trap 1, external displays: Capsomnia [#33](https://github.com/fuji-mak/Capsomnia/issues/33)/[#34](https://github.com/fuji-mak/Capsomnia/pull/34): it also turned off the external monitor in clamshell; fix checks online external displays via CoreGraphics and fails safe.
- Trap 2, remote desktop and lock: keepresso [#18](https://github.com/gyorgysh/keepresso/issues/18) and [#62](https://github.com/gyorgysh/keepresso/issues/62): re-sleeping the display every few seconds returns remote sessions to the lock screen; fix holds the panel at 0% brightness instead. letitbrew [#53](https://github.com/ruban-24/letitbrew/issues/53): display blank/auto-lock loop after reopen on 27.2.
- Trap 3, backlight restore: Insomnia [#121](https://github.com/krishhgg/Insomnia/issues/121)/[#171](https://github.com/krishhgg/Insomnia/pull/171): saved keyboard backlight 0 and restored it, leaving it off; "a close that reads 0 leaves the keyboard to macOS".
- Brightness-0 alternative via private `DisplayServices`: Awayke [#7](https://github.com/daemonphantom/Awayke/issues/7), turnintoserver and MacMiniMode READMEs ("Only the backlight changes, so the Mac does not lock and remote desktop or running apps are not interrupted"). keepresso PR [#11](https://github.com/gyorgysh/keepresso/pull/11): drop the display assertion only when lid shut with no external display.
- Wide Awake: offer "Display off when lid closes" with two methods (sleep display / backlight to 0), auto-skip when an external display is online or a screen-sharing session is active.

### 8. Locking with the lid closed (places: 7)
- Insomnia PR [#71](https://github.com/krishhgg/Insomnia/pull/71): with `disablesleep 1` "the lock that normally comes with that sleep never happens"; `IORequestIdle` sleeps the display but "does not lock"; implemented via `SACLockScreenImmediate` from `login.framework` through `dlopen` (private API, so must fail loudly). Maintainer required copy saying computer-use agents "wait until you sign in".
- Insomnia [#159](https://github.com/krishhgg/Insomnia/issues/159): opposite need, keep the screen on and unlocked for computer-use agents, UI test runners and screenshot scripts.
- vorssaint [#4623](https://github.com/vorssaint/vorssaint-utils/issues/4623) (lock on lid close), [#4741](https://github.com/vorssaint/vorssaint-utils/issues/4741) "Away mode: alert when the lid is opened". MacMiniMode PR [#3](https://github.com/Pama-Lee/MacMiniMode/pull/3): lock when the lid opens instead. ClamDown README: "Locks the screen the moment the lid closes."
- Sandboxed apps can't call `SACLockScreenImmediate`; Amphetamine's keycode hack failed on Dvorak (already in existing file), so this is a direct-download-only feature.

### 9. Timer correctness across sleep, clock steps and "until" times (places: 5)
- Raycast Coffee [#34023](https://github.com/raycast/extensions/issues/34023): `caffeinate -t` uses `dispatch_after` from `DISPATCH_TIME_NOW`, based on `mach_absolute_time`, so timed sessions "run past their end time by however long the Mac slept". [#34020](https://github.com/raycast/extensions/issues/34020): converting an end time to `-t` seconds ends late after startup delay or a clock change.
- Insomnia PR [#120](https://github.com/krishhgg/Insomnia/pull/120): one-shot deadline timer fired a few ms early because "macOS steps the clock back by 10 to 30 ms now and then", and the session stuck at 00:00 with sleep still disabled.
- PowerToys [#41205](https://github.com/microsoft/PowerToys/issues/41205): `--expire-at=01:00` at 23:00 was treated as past and left Awake in "zombie mode"; duongdev/wakeful [#6](https://github.com/duongdev/wakeful/pull/6): "A past time means tomorrow".
- (KYA #157's negative timer is already in the existing file; this adds the opposite failure.)
- Wide Awake: never pass `-t` to `caffeinate`; store wall-clock deadlines, re-check on wake and on `NSSystemClockDidChange`, re-arm if early.

### 10. Agent/command-tied holds leak or end early in predictable ways (places: 8)
- Waiting for the user is not work: adrafinil [#20](https://github.com/kageroumado/adrafinil/issues/20) (AskUserQuestion/ExitPlanMode held ~48 min); keepresso [#56](https://github.com/gyorgysh/keepresso/issues/56): "stayed awake from a Saturday afternoon until Monday morning with no agent doing any work"; letitbrew [#23](https://github.com/ruban-24/letitbrew/issues/23) added "Waiting for you" which releases holds.
- Background work outlives the turn: adrafinil [#7](https://github.com/kageroumado/adrafinil/issues/7) (sub-agents after `Stop`); letitbrew PR [#49](https://github.com/ruban-24/letitbrew/pull/49): Copilot Esc fires no hook, "a cancelled turn could hold the Mac for up to 12 hours".
- CLI ergonomics: adrafinil [#25](https://github.com/kageroumado/adrafinil/issues/25): `release` with the key format `status --json` printed exited 0 and released nothing; "my cleanup script 'released' 24 assertions with exit 0 and zero effect".
- Child process lifetime: wakepy PR [#572](https://github.com/wakepy/wakepy/pull/572): `caffeinate` leaked when Python was killed; Raycast Coffee zombie `caffeinate` children [#9410](https://github.com/raycast/extensions/issues/9410), [#26512](https://github.com/raycast/extensions/issues/26512) ("~4/min").
- Claude Code itself runs `caffeinate -i -t 300` ([raycast #32378](https://github.com/raycast/extensions/issues/32378)), so the diagnostics window should attribute `caffeinate` to its parent process.
- Wide Awake: `wideawake run` must hold via its own assertion tied to its pid (dies with it) and forward signals; `wait <pid>` should report "pid exited" vs "timed out"; CLI exits non-zero when nothing matched; every hold gets a max lifetime default.

### 11. Power-source automation needs debounce and must not fight manual sessions (places: 7)
- vorssaint [#4263](https://github.com/vorssaint/vorssaint-utils/issues/4263): plugging an iPhone into the same charger "the Mac briefly loses power", so "Keep awake when power is connected" flickers the external display; asks for a 10-20 s delay. clapet [#13](https://github.com/mbenoukaiss/clapet/issues/13): same shared-adapter blip puts the Mac to sleep on Tahoe.
- vorssaint [#4501](https://github.com/vorssaint/vorssaint-utils/issues/4501)/PR [#4833](https://github.com/vorssaint/vorssaint-utils/pull/4833): power rule only ended sessions it started; a restored Infinite manual session ignored unplug.
- Demand for "follow the adapter" mode: MacMiniMode (whole product), Awayke [#11](https://github.com/daemonphantom/Awayke/issues/11), adrafinil PR [#41](https://github.com/kageroumado/adrafinil/pull/41), Insomnia [#186](https://github.com/krishhgg/Insomnia/issues/186), Lidless PR [#20](https://github.com/nghialuong/Lidless/pull/20) (separate "armed" intent from live state, list the failed checks).
- Wide Awake: debounce power events (default ~10 s), define precedence (safety cutoff beats any session; "on power" trigger never ends a manual session unless the user opts in), show why an armed trigger isn't active.

### 12. Network and reachability with the lid closed (places: 5)
- Sleepless [#13](https://github.com/Aboudjem/Sleepless/issues/13): router blip at 03:55, Mac never rejoined Wi-Fi, "around 840 failed connections in a row" over 14 h; PR [#14](https://github.com/Aboudjem/Sleepless/pull/14) power-cycles Wi-Fi after 3 min without a path.
- Insomnia hotspot failover ([#141](https://github.com/krishhgg/Insomnia/issues/141), [#153](https://github.com/krishhgg/Insomnia/pull/153): iPhone hotspot names use a typographic apostrophe); Capsomnia PR [#122](https://github.com/fuji-mak/Capsomnia/pull/122).
- Remote status: Insomnia [#182](https://github.com/krishhgg/Insomnia/issues/182) opt-in webhook every 30 min (seconds left, battery, thermal, lid); letitbrew PR [#87](https://github.com/ruban-24/letitbrew/pull/87) keeps the hold up to 15 s so the "going to sleep" phone alert actually sends; turnintoserver iMessage/Bark low-battery pushes.

### 13. Menu bar on macOS 26/27: concrete breakages (places: 9)
- Insomnia [#60](https://github.com/krishhgg/Insomnia/issues/60) (6 reactions)/[#93](https://github.com/krishhgg/Insomnia/pull/93): on macOS 27 "a click on the status item arrives only on release, as a mouseDown/mouseUp pair placed at the item's center"; press-and-hold controls broke.
- domzilla/Caffeine [#14](https://github.com/domzilla/Caffeine/pull/14): status window had zero height on 26.6.1 because the item was created before switching to accessory activation policy.
- Insomnia [#188](https://github.com/krishhgg/Insomnia/issues/188): with Thaw on macOS 27, "MenuBarAgent refuses to place menu bar items for apps running outside `/Applications/`".
- double-shot [#5](https://github.com/noahelhadedy/double-shot/issues/5): 26 pt icon clipped on external displays' 24 pt menu bar.
- adrafinil [#18](https://github.com/kageroumado/adrafinil/issues/18): closing Settings quit the app ~2 s later via automatic termination; [#9](https://github.com/kageroumado/adrafinil/pull/9)/[#11](https://github.com/kageroumado/adrafinil/pull/11): hidden icon was a dead end, fixed by opening the panel in a window on reopen. KYA [#239](https://github.com/newmarcel/KeepingYouAwake/pull/239): maintainer declined a hide-icon setting because Tahoe has it natively.
- domzilla/Caffeine [#5](https://github.com/domzilla/Caffeine/pull/5) (7 reactions): template image.
- Wide Awake: disable automatic/sudden termination, set accessory policy before creating the status item, require `/Applications`, 18-22 pt icon, handle reopen when hidden.

### 14. Updates, installers and Homebrew (places: 10)
- Never restart while holding: adrafinil PR [#21](https://github.com/kageroumado/adrafinil/pull/21) installs updates only when idle and "never while agents are awake" (unreachable daemon counts as "no"). [#36](https://github.com/kageroumado/adrafinil/issues/36): updater swapped the bundle but kept running the deleted binary. lockpaw PR #58: install "at a quiet moment, not on quit".
- pkg pitfalls: Capsomnia [#161](https://github.com/fuji-mak/Capsomnia/issues/161) (payload unreadable, fixed by shipping "readable regardless of the build umask"), [#53](https://github.com/fuji-mak/Capsomnia/issues/53) (`stat /dev/console` returned root on a macOS 27 beta).
- Homebrew cask is requested almost everywhere: TY-teo [#2](https://github.com/TY-teo/StayAwake/issues/2)/[#3](https://github.com/TY-teo/StayAwake/pull/3), vigil [#7](https://github.com/dbuskariol/vigil/issues/7), Lidless [#30](https://github.com/nghialuong/Lidless/issues/30), Insomnia [#67](https://github.com/krishhgg/Insomnia/issues/67) (4 reactions), letitbrew [#56](https://github.com/ruban-24/letitbrew/issues/56), bulchimbeon [#6](https://github.com/s3onghyun/bulchimbeon/issues/6). Capsomnia [#97](https://github.com/fuji-mak/Capsomnia/issues/97) shows the path: homebrew/cask PR 286638 merged; reviewers required the latest stable version, dropped `livecheck`; `auto_updates true` only if an in-app updater exists; `uninstall` must remove helper, sudoers and LaunchAgent.

### 15. Lid-close actions beyond staying awake (places: 4)
- Insomnia: freeze listed apps with `SIGSTOP` on lid close (Slack, WhatsApp, Discord by default), mute audio, Low Power Mode, pause countdown. Bug [#184](https://github.com/krishhgg/Insomnia/issues/184): closed in a bag then docked to an external display without opening, apps stayed frozen and muted. [#168](https://github.com/krishhgg/Insomnia/pull/168): monitor speakers have mute but no volume control.
- letitbrew README: "Closed-lid work runs in Low Power Mode. Your exact energy mode returns when the lid opens."
- Awayke PR [#6](https://github.com/daemonphantom/Awayke/pull/6): new session type **"Until lid is reopened"**; PR [#9](https://github.com/daemonphantom/Awayke/pull/9): read the lid state from the notification's `messageArgument`, not the registry, or a fast close/open is dropped.

### 16. Session/assertion health after wake and on failure (places: 5)
- vorssaint [#4707](https://github.com/vorssaint/vorssaint-utils/issues/4707)/PR [#4728](https://github.com/vorssaint/vorssaint-utils/pull/4728): icon showed active while the `PreventUserIdleDisplaySleep` assertion had failed; fix ends the session when any requested protection isn't acquired.
- duongdev/wakeful PR [#8](https://github.com/duongdev/wakeful/pull/8): after wake and user switch, check `IOPMAssertionCopyProperties` and re-create if gone.
- PowerToys [#32544](https://github.com/microsoft/PowerToys/issues/32544) and [#29784](https://github.com/microsoft/PowerToys/issues/29784): settings ignored after wake; tray stays "checked" after expiry.
- keepresso PR [#38](https://github.com/gyorgysh/keepresso/pull/38)/[#39](https://github.com/gyorgysh/keepresso/pull/39): a trigger started a session during DarkWake; process scans begun before sleep looked fresh after wake. Invalidate observations at the sleep boundary.

### 17. Display-awake vs lock: make it a per-session choice, not global (places: 5)
- PowerToys [#49386](https://github.com/microsoft/PowerToys/issues/49386) shipped "drop the display hold while locked" in 0.102, then [#51529](https://github.com/microsoft/PowerToys/issues/51529) (8 reactions) asked to restore the old behavior for Codex/Claude sessions with docks. Same split as KYA #98 in the existing file, now confirmed on Windows after a default change.
- keepresso PR [#10](https://github.com/gyorgysh/keepresso/pull/10): maintainer rejected a quick toggle in favor of automatic rules (display assertion drops only with lid shut and no external display).
- Awayke [#8](https://github.com/daemonphantom/Awayke/issues/8): holding `PreventUserIdleDisplaySleep` alongside `disablesleep` stops the screensaver and external monitor idle sleep.
- duongdev/wakeful #8: Shortcuts "Display" parameter per session (Use setting / Keep awake / Let sleep).

### 18. Presence ("stay green in Teams") is fragile and flagged by EDR (places: 4)
- keepresso [#16](https://github.com/gyorgysh/keepresso/issues/16): Teams went Away after 5 min; "mouse move method" fixed it. [#35](https://github.com/gyorgysh/keepresso/issues/35): synthetic F15 resets system idle, so the app mistook its own poke for user input and fired every 11 s.
- Jiggler [#43](https://github.com/bhaller/Jiggler/issues/43)/[#44](https://github.com/bhaller/Jiggler/issues/44): after Tahoe, Zen jiggle kept the Mac awake but Teams still went Away; [#33](https://github.com/bhaller/Jiggler/issues/33): "Jiggler blocked by Microsoft Defender" on a company Mac.
- Wide Awake: if a mouse-move option exists, ignore self-generated events in idle accounting, and expect corporate EDR to flag it.

### 19. Smaller ideas with one or two sources
- **Enterprise policy granularity**: PowerToys [#40546](https://github.com/microsoft/PowerToys/issues/40546): admin wants to disable only "awake indefinitely"; [#49141](https://github.com/microsoft/PowerToys/issues/49141) (53 reactions, redesigned flyout with "Attach to a process") drew an admin objection that it works like a jiggler to bypass lock timeouts. Candidate managed-preference keys: max duration, allow lid mode, allow indefinite.
- **CLI while the app runs must talk to the app**: PowerToys [#16220](https://github.com/microsoft/PowerToys/issues/16220): CLI invocation "fails silently" when the tray instance runs. Insomnia PR [#99](https://github.com/krishhgg/Insomnia/pull/99) drives the running app via atomic `rename(2)` request files.
- **Hover/diagnostics lists what's holding the session**: caffeine-ng #139 "Hovering mouse over the widget should show a list of applications that are keeping caffeine active". GNOME caffeine [#173](https://github.com/eonpatapon/gnome-shell-extension-caffeine/issues/173) (9 reactions): notification "Auto suspend and screensaver disabled" reads as turning something off; say what is on.
- **Never block manual sleep from the plain keep-awake mode**: GNOME caffeine [#353](https://github.com/eonpatapon/gnome-shell-extension-caffeine/issues/353) (12 reactions): extension inhibited manual suspend.
- **SIGINT children before manual sleep**: sunknudsen/wakeful ("gracefully handle manual sleep by sending SIGINT to child processes") for `wideawake run`.
- **Block shutdown/restart during a job**: wakepy [#489](https://github.com/wakepy/wakepy/issues/489); Windows Don't Sleep 10.44 ("prevents standby, hibernate, shutdown and restart", plus "Network Traffic based" and "CPU Load based" rules, softwareok.com, read 2026-12-10).
- **Keep USB DAC / external drive awake**: vorssaint [#4875](https://github.com/vorssaint/vorssaint-utils/issues/4875) (silent stream), [#4817](https://github.com/vorssaint/vorssaint-utils/issues/4817) ("Many users rely on separate apps like Amphetamine solely for its 'Drive Alive'").
- **Health check / copy diagnostics**: MacMiniMode README (checks Remote Login, Screen Sharing, battery, power settings; "Copy Diagnostics"). Fits Wide Awake's diagnostics window.
- **Stats**: vigil PR [#2](https://github.com/dbuskariol/vigil/pull/2) per-session and lifetime (total, lid-closed, longest).
- **MCP control**: MacMiniMode PR [#4](https://github.com/Pama-Lee/MacMiniMode/pull/4) (2 reactions), adrafinil README ("CLI and MCP access").
- **Control Center toggle**: modafinil [#5](https://github.com/narcotic-sh/modafinil/issues/5) (declined; motivation was crowded menu bars).
- **"Return to Automatic after a manual timer"**: keepresso [#54](https://github.com/gyorgysh/keepresso/issues/54), implemented.
- **Idle wakeups**: bulchimbeon [#1](https://github.com/s3onghyun/bulchimbeon/issues/1): installed build woke ~600 times per 5 s vs ~15 for dev. turnintoserver [#1](https://github.com/QianYushi/turnintoserver/issues/1): rewrote a 6 MB plist every 31 s, "开机17天写入数据约366GB" (366 GB in 17 days). Budget wakeups and disk writes.
- **Remote desktop clears host state**: Capsomnia [#75](https://github.com/fuji-mak/Capsomnia/issues/75) (client syncs Caps Lock off) and [#63](https://github.com/fuji-mak/Capsomnia/issues/63) (IME switch clears Caps Lock). Lesson: any trigger that reads mutable user-facing state needs protection from external writers.

---

## 3. Method notes and gaps
- Issue/PR lists capped at 200-300 per repo (vorssaint-utils and wakepy hit the cap; only keep-awake-titled items were read for vorssaint).
- domzilla/Caffeine and lvillani/chai have issues disabled; only PRs read.
- caffeine-ng is on Codeberg; only titles and comment counts read via its API, not bodies.
- PowerToys: 400 most recent `Product-Awake` issues listed, 14 read in full.
- Raycast extensions: issue titles searched for Coffee/caffeinate/Amphetamine/Sleepless; 12 read.
- Windows Don't Sleep is closed source; only its product page was read.
- Stars change fast for 2026 repos; Insomnia went from 0 to 2,244 in under 3 months.
- Not checked: whether letitbrew and vigil use SMAppService or sudoers (README wording only).

## 4. Commit-history lessons (read 2026-12-11)

Fix commits read from 18 repos. Sources are commit hashes in each repo.

| Lesson | Source | Wide Awake |
| --- | --- | --- |
| A hung `pmset` stops a helper for good; give it a time limit | delef/ClamDown bdf6cbd | Helper now kills `pmset` after 10 s and reports it |
| One failed "turn sleep back on" leaves the Mac unable to sleep with nothing left to undo it; retry | gyorgysh/keepresso 995e7c5 | Helper watchdog retries a failed switch-off while it still owns the flag |
| After an update, launchd keeps running the old helper | nghialuong/Lidless e27a582; sorkila/lockpaw b2d5577 | Helper exits when its binary was replaced and nobody holds it; launchd starts the new one on demand |
| Mirrored external displays weren't counted | newmarcel/KeepingYouAwake 2402f3e (#210) | External displays count whether or not they mirror |
| XPC error handlers in a main-actor class crash under Swift 6 | kageroumado/adrafinil ae056f6, 0fc5b92 | Already `@Sendable`; same class of bug as our 1.0.0 helper crash |
| `isolated deinit` aborts on macOS 26.2 | krishhgg/Insomnia 8f1ddb9, d06aa88 | Not used |
| Validate the XPC peer's running code, not the file at its path; fail closed | kageroumado/adrafinil 5b81a03, ffdd300 | `setCodeSigningRequirement` checks the running peer; no team id refuses all |
| A missing `SleepDisabled` line in `pmset -g` means off | delef/ClamDown 0a63b63 | We read the I/O Registry; a missing key reads as off |
| Lid state must come from the clamshell message, or a fast close/open is lost | daemonphantom/Awayke fd736fc | Already read from the message argument |
| Re-read trigger inputs after wake before acting on them | gyorgysh/keepresso cce3801, 8c163fe | Triggers re-read live state on each refresh |

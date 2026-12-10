# Lock the Mac when the lid closes in lid-closed mode

**Decided:** 2026-12-11

## What
When the lid closes while lid-closed mode is active and no external display is connected, the app calls `SACLockScreenImmediate` from the private `login.framework` (loaded with `dlopen`), then sleeps the display. It's on by default, and can be turned off in Settings › Lid Closed and with `wideawake settings set lid-lock off`. If the call fails, the app logs it and posts a notification. Only the direct download has it.

## Why
- **Observed on a real Mac.** On 2026-12-11, with "require password immediately" set (`sysadminctl -screenLock status`: immediate), closing the lid in lid-closed mode left the Mac unlocked. loginwindow logged "clamshell closed, but screen is not locked. Ignoring". `pmset displaysleepnow` didn't lock either, because closing the lid disconnects the built-in display instead of sleeping it.
- **Most-requested in other trackers:**
  - KeepingYouAwake #165 and #205.
  - NoSleep #9, #14, #28 and #30.
  - Amphetamine Enhancer #11.
  - Insomnia PR #71, which uses the same call. See `docs/research/open-source-repos.md` §8.
- **Rejected:**
  - Sending Control-Command-Q as a keystroke. Amphetamine's version broke on Dvorak (`docs/research/amphetamine.md` §1.6), and it needs Accessibility permission.
  - Relying on display sleep (above).
- **App Store edition:** it has no lid-closed mode, and private API would fail review, so the code is compiled out with `APP_STORE`.

## Revisit when
- macOS ships a public lock API.
- The symbol disappears in a macOS release. The notification will say so.
- Users of screen sharing or computer-use agents ask for lid-closed mode without the lock. They can switch it off today.

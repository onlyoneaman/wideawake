# End-of-session actions, keeping drives awake, AlDente warning

Date: 2026-12-11

## What

1. **When it ends.** A session can carry an action: sleep, lock or shut down. It runs only when the session ends by itself (time up, `run`/`wait` command finished, watched app quit, file stopped changing) and no other session is still running. Turning a session off, replacing it, a trigger ending or a safety stop never runs it. Shut down posts a notification and waits 60 seconds; starting any session cancels it. The menu's choice resets after a session with an action ends, so a shut down never carries over to later sessions. CLI: `--then sleep|lock|shutdown`; MCP: `then` on keep_awake. Links can't set it.
2. **Drives.** Setting "Keep external drives awake during sessions" (off by default). While any session runs, writes and fsyncs a 20-byte hidden file `.wideawake-keepalive` at the root of every mounted, writable, non-root volume that isn't known to be internal (external disks, disk images, network shares) once a minute, and deletes it when the sessions end or the app quits. It opens the file with `O_NOFOLLOW` and writes only if it is a regular file with one link, so a drive can't redirect the write to another file.
3. **AlDente warning.** When AlDente is running, `wideawake why`, the diagnostics window, and the menu (while lid-closed mode is asked for) say it can switch sleep back on.

All three are in the direct download only.

## Why

- Comparable apps ship these and users ask for them; see `docs/research/2026-12-competitor-updates.md` (Amphetamine 6 session-end scripts and Drive Alive, vorssaint #2754 and #2999, Amphetamine reviews from 2026-09 and 2026-11).
- AlDente 1.40.x re-enables sleep after power changes without checking who disabled it, which sleeps lid-closed Macs ([AlDente#1867](https://github.com/AppHouseKitchen/AlDente-Battery_Care_and_Monitoring/issues/1867), confirmed by AlDente staff). Our helper re-asserts within 5 seconds, but a Mac with the lid already shut can sleep in that window, so the user needs to know.
- Links can't set an end action because any web page can open a `wideawake://` link.
- Shut down goes through `osascript` to System Events in a child process so the app doesn't freeze while macOS asks for Automation permission the first time.
- App Store edition: the sandbox only grants read access to user-picked files, so it can't write to drives, and sending Apple Events to System Events would need a temporary-exception entitlement that App Review questions. Locking uses the private `SACLockScreenImmediate`, which the App Store build already leaves out.

## Verified

- Lock: a 1-minute `--then lock` session locked the screen 2 seconds after it ended (loginwindow log shows `SACLockScreenImmediate` from Wide Awake).
- Gating: `run --then lock` with another session running did not lock.
- Shut down: the 60-second countdown started when the session ended and a new session canceled it. The actual shut down and its Automation prompt were not run.
- Sleep: not run on hardware (it would suspend the test). It calls `pmset sleepnow`, the same tool the app already uses for `displaysleepnow`.
- Drives: on a writable disk image, the file appeared within a second of the session starting and was removed when it ended.
- AlDente: a stand-in process at `AlDente.app/Contents/MacOS/AlDente` triggered the warning in `why` and in the menu.

## Revisit when

- AlDente ships a release that checks who set `SleepDisabled` (track #1867): drop or narrow the warning.
- Users ask for these in the App Store edition: drives would need a folder picker with security-scoped bookmarks and the read-write entitlement.
- Someone reports a shut down they didn't expect.

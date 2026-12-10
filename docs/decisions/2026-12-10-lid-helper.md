# Lid-closed mode: SMAppService helper that holds sleep off per connection

**Decided:** 2026-12-10

## What
A LaunchDaemon registered with `SMAppService.daemon`, reached over XPC with `NSXPCConnection(machServiceName:options: .privileged)`. `SleepDisabled` is on while at least one live connection asks for it.

## Why
- **Crash safety.** Leaving the Mac unable to sleep after a crash is the failure users report most about other tools (`docs/research/amphetamine.md`, finding 8). Tying the hold to the XPC connection means launchd ends it when the app dies.
- **Rejected alternatives:**
  - A `sudoers.d` rule for `pmset` (Amphetamine Power Protect, StayAwake). It only works for admin accounts, leaves files behind, and can't revert on its own after a crash.
  - Asking for a password every time.
  - A kernel extension (NoSleep). Dead on Apple Silicon.
- **Lessons from other projects' issue trackers** (`docs/research/open-source-repos.md`):
  - The helper re-applies the flag after power-source changes and every 5 seconds.
  - It only clears a flag it set itself.
  - It reads state from the I/O Registry instead of parsing `pmset`.
  - It puts a closed Mac to sleep when a session ends.
  - It verifies the client's code signature rather than its pid.

## Revisit when
- macOS adds a public API to hold off clamshell sleep.
- Approval friction (System Settings › Login Items, admin password) shows up as the top support question.

## History
- 2026-12-10: chosen.

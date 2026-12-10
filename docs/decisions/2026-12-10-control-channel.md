# CLI and app talk over a Unix socket; commands hold sessions by keeping it open

**Decided:** 2026-12-10

## What
- The app listens on `control.sock` in the app group container. The socket is mode 0600, and the peer must have the same uid (`getpeereid`). Each request is one JSON line.
- `run`, `wait`, `watch` and Focus sessions are `.client` sessions: the connection stays open for the session's life, and the app ends the session when it closes.

## Why
- Unix sockets work for an unsandboxed CLI talking to a sandboxed app through a shared app group, and can return replies. Distributed notifications can't reply. URLs can't reply and any page can open them.
- Connection-held sessions need no pid polling. The sandbox may block inspecting other processes, and pid reuse can keep a stale session alive. A killed command ends its session at once, as tested on 2026-12-10 with `kill -9`.

## Revisit when
- Usernames long enough to exceed `sun_path` (104 bytes) show up in reports.

## History
- 2026-12-10: chosen.

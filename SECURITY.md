# Security

The direct download installs a helper that runs as root. Its only job is to switch `pmset disablesleep` on and off for Wide Awake, and it accepts connections only from the Wide Awake app signed by the same team (see `Helper/main.swift`).

If you find a way to make the helper do anything else, to talk to it from another app, or to leave sleep switched off after Wide Awake quits, please report it privately through [GitHub's private vulnerability reporting](https://github.com/onlyoneaman/wideawake/security/advisories/new) rather than a public issue.

Only the latest release gets fixes.

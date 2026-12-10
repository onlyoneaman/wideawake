import Foundation

/// Instructions for AI coding agents, shared by `wideawake agents`, the app's copy button and the website.
public enum AgentGuide {
    public static let text = """
    # Wide Awake: instructions for AI agents

    Wide Awake keeps this Mac from sleeping. Use its `wideawake` command so long tasks (builds, test suites, downloads, training runs) aren't cut off when the Mac would idle-sleep.

    Check it is installed: `wideawake version`. If the command is missing, ask the user to install it; Wide Awake › Settings › Automation shows how.

    ## Commands
    - `wideawake run --label "<what you're doing>" -- <command> [args...]`
      Keeps the Mac awake while the command runs, then lets it sleep. Exits with the command's own status. Use this for anything long.
    - `wideawake wait <pid> --label "<what you're doing>" &`
      Keeps the Mac awake until a process you already started exits.
    - `wideawake on 2h --label "<what you're doing>"`
      Keeps the Mac awake for a set time. Prints a session id.
    - `wideawake off <id>`
      Ends a session you started. Ids are in `wideawake status --json`.
    - `wideawake status --json`
      Every running session, lid-closed state, battery and heat, as JSON.
    - `wideawake why --json`
      Every app keeping the Mac awake, and which app started it.
    - `wideawake --help`, `wideawake <command> --help`
      Every command and option.

    ## Rules
    - Prefer `run` or `wait` over `on`. They end on their own, even if you are interrupted.
    - Always pass `--label` with a short description, so the user can see why the Mac is awake.
    - Only add `--lid` (stay awake with the lid closed) if the user asked for it. A closed MacBook running a long job gets warm.
    - Don't end sessions or change settings you didn't start unless the user asks.
    - Exit code 69 means the Wide Awake app isn't installed or couldn't start.
    """
}

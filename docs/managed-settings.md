# Managed settings

Organizations can limit Wide Awake with a configuration profile (MDM, or System Settings › Privacy & Security › Profiles). Settings go in the `ai.amankumar.wideawake` preference domain. Wide Awake only reads values a profile forces, so users can't change them with `defaults write`.

| Key | Type | Effect |
| --- | --- | --- |
| `MaxSessionMinutes` | Integer | Timed sessions last at most this long, and sessions with no end become timed ones of this length. Sessions tied to an app, a command, a file or a trigger are not capped. |
| `AllowLidClosedMode` | Boolean | `false` turns lid-closed mode off and hides it from the menu. |
| `AllowKeepScreenOn` | Boolean | `false` lets the screen sleep (and lock) on its usual schedule during every session, and hides the Screen On control. |

Settings › General names whatever the profile limits. [`wideawake-managed-example.mobileconfig`](wideawake-managed-example.mobileconfig) is a starting point.

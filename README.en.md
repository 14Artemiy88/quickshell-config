# quickshell-widgets

[Русский](README.md) | [**English**](README.en.md)

**A customizable desktop shell built with Quickshell for Linux and Wayland.**

Widgets, a compact Bar, a dashboard, a launcher, and notifications come together in one shell. Shape the look, layout, and behavior of each module around your workflow — from compact indicators to a dashboard full of useful shortcuts.

`Widgets` · `Bar` · `Dashboard` · `Launcher` · `Notifications` · `Profiles & Themes`

## Features

| Area | What's included |
|---|---|
| **Bar** | Compact indicators for running applications, the selected keyboard layout, available system updates, and unread Gmail messages. |
| **Widgets** | Clock and date, CPU and RAM, network traffic and connections, volume and audio streams, CAVA, weather, calendar notes, timers and alarms, Player, and Mopidy. Timers support one-time and weekly schedules with calendar date selection and editable saved events; each schedule starts a regular countdown with the configured duration and an optional comment, and follows the system time zone. If the scheduler wakes after the event start, the countdown begins with only the remaining time and still ends at the original deadline (scheduled start + duration); events already past that deadline are skipped. The duration field supports mouse-wheel adjustment by one minute (ten with Shift) and middle-click reset to 30 minutes. |
| **Dashboard** | Today, System, Network, Weather, and Media cards. Change their visibility, order, and size; the grid adapts to the available space. DND controls and notification history are built in. |
| **Launcher** | Launch apps and commands, switch windows, browse the clipboard, control power and network, explore packages and projects, use Pass, or calculate. Includes custom actions, favorites, search, a command palette, and emoji/Unicode pickers. |
| **Notifications** | Popup cards, session-only recent notification history, per-app Do Not Disturb rules, and on-screen indicators for volume, media, and DND. |
| **Settings** | Searchable settings, keyboard shortcuts, named profiles, and color themes. Configure typography, colors, sizes, positions, scaling, and animations — including per-module options. |
| **Interaction** | Drag and drop to reorder items in Settings, Launcher, Dashboard, Player, Timer, and Mopidy queues. |

Dashboard cards are informational: clicking a card surface does not open another view. Use the shared settings button in the top-right corner to configure the Dashboard. The panel can also be toggled over IPC: `qs -c <config-path> ipc call dashboard toggle`.

Custom Launcher actions are stored in the user-action catalog: the bare `:` lists all complete records, while the palette stays dedicated to built-in navigation. Optional Vim navigation (`Ctrl+J/N` and `Ctrl+K/P`) is disabled by default and can be enabled in Settings. Navigation hints are shown by default and can be changed with the “Show navigation hints” setting.

## Requirements

The core shell requires:

- Linux running a **Wayland** session;
- **Quickshell** with Qt Quick and Wayland support;
- **Bash** and `jq`;
- `dbus-send` or `busctl` to check the user D-Bus session;
- the system `awk` utility for helper scripts.

`curl` is used by network integrations such as weather and Mopidy. Some features have additional dependencies:

| Feature | Additional requirements |
|---|---|
| Audio visualization | `cava` |
| Network connections | NetworkManager and `nmcli` |
| Volume control | `pactl` and/or `wpctl` |
| Media control | An MPRIS-capable player; some backends use `playerctl`, MPV IPC uses `socat` |
| Mopidy | A running Mopidy server with an HTTP JSON-RPC API |
| Clipboard | `cliphist` and `wl-copy` |
| Pass password manager | `pass` and `wl-copy` |
| Niri window list | Niri and the `niri` command |
| Run commands in a terminal | `foot` and Zsh |
| Nix package search | Nix and access to `search.nixos.org` |
| Weather | A Gismeteo API token, entered in Settings |
| Running application icons in Bar (KDE Plasma) | The `org.kde.taskmanager` QML module from Plasma Workspace (Debian package: `qml6-module-org-kde-taskmanager`); the installer registers a hidden Quickshell desktop entry for KWin window-list access |
| Keyboard layout indicator in Bar | `qdbus6` or `qdbus` and `dbus-monitor` (KDE Plasma; without `dbus-monitor`, a fallback poll is used) |
| Update indicator in Bar | `pkcon` (PackageKit) or `checkupdates` (Arch Linux) |
| Initial Gmail connection | `socat` and `openssl` for the one-time OAuth loopback callback |

These integrations are optional. Missing an optional utility disables the related feature, not the entire shell.

## Install and launch

From the project directory, run:

```sh
./install.sh
```

The installer places the Quickshell files in `~/.config/quickshell/desktop-shell` (respecting `XDG_CONFIG_HOME`) and preserves existing user settings and data.

Start the shell:

```sh
quickshell -c "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/desktop-shell"
```

Some distributions provide the executable as `qs`; use `qs` with the same `-c` argument in that case. To update, run `./install.sh` again from the project directory.

On KDE Plasma 6, the installer also creates a hidden `org.quickshell.widgets.desktop` application entry that grants KWin window-list access to the running-app indicator in Bar. The entry does not appear in the application launcher. Restart Quickshell after installation; if the window list remains empty, log out and back in once so KWin reloads application metadata. For a non-standard binary location, pass it explicitly: `QUICKSHELL_BIN=/path/to/quickshell ./install.sh`. Inspect or remove the permission entry with `scripts/bar_plasma_access status` and `scripts/bar_plasma_access remove`.

Running-app icons in the Bar represent the desktop-wide application set on every monitor: they are not limited to windows on the current screen, and minimized windows remain listed. KDE icons are resolved by exact `AppId` and launcher URL desktop-entry matches, avoiding fuzzy guesses that could display another application’s icon.

## User data

Settings, profiles, and secrets are stored separately from the installed shell files — by default in `~/.config/quickshell-widgets/`. Calendar notes and marks are stored in `~/.local/share/quickshell-widgets/` (respecting `XDG_DATA_HOME`). Updating the project files should therefore leave user settings intact. The weather token and Gmail OAuth credentials are kept in a separate local secrets file.


### Gmail unread counter

The Gmail indicator is integrated into the Bar. It shows the number of unread Inbox threads and retains the last known count with a stale marker during temporary errors. `scripts/gmail poll` returns JSON with unread thread and message counts, while `scripts/gmail status` reports the last known state. The integration reads only the `INBOX` label; it does not request message bodies, subjects, or senders. OAuth uses the `gmail.labels` scope. This scope permits label management, but this backend only makes a GET request for the counter.

To connect an account, create a Google Cloud project, enable the Gmail API, and create an OAuth Client ID of type **Desktop app**. If the integration is only for one account, choose **Personal mode** when available: the project is limited to its creator's account and is not subject to the seven-day refresh-token expiry. If you use the **External** audience, set the app publishing status to **In production**: authorizations and refresh tokens for External apps in Testing expire after 7 days for this scope. Then run:

```sh
scripts/gmail client-id YOUR_DESKTOP_CLIENT_ID
scripts/gmail client-secret  # paste the Client Secret; input is hidden
scripts/gmail authorize
scripts/gmail poll
```

Get the Client Secret from the same Desktop OAuth client entry. Because the token endpoint returned `client_secret is missing`, it is included in both the authorization-code exchange and token refresh. Enter it with `scripts/gmail client-secret`: input is hidden and the value is stored only in the local `secrets.json` file with mode `600`, not in settings or profiles. For Desktop apps, Google does not treat this as a confidential application secret; PKCE remains the security protection for the flow.

The one-time browser authorization requires `socat` and `openssl`; regular polling uses only `curl` and `jq`. Other commands: `scripts/gmail status`, `scripts/gmail open`, and `scripts/gmail disconnect`. When the Gmail API rejects a request, the JSON `apiErrorReason` field distinguishes a disabled API, insufficient OAuth scope, Workspace policy, and quota errors; reauthorization is needed only for a scope problem or a revoked refresh token.

## Notification notes

The DND application catalog is built from Quickshell notification events and remains the **only source for new DND entries**. KDE's historical `knownApplications` catalog was reviewed but intentionally not merged, keeping the shell independent of Plasma's internal storage. Do not call `forgetKnownApplication()` to clean up an entry for this shell; that can remove saved Plasma notification settings.

### NotificationServer and D-Bus lifecycle

`NotificationServer` owns `org.freedesktop.Notifications` for the lifetime of the Quickshell process. At startup, the shell checks the user session bus immediately. If the bus is unavailable, retries use exponential backoff at 1, 2, 4, 8, 16 seconds and then at most once every 30 seconds; the timer stops after success. The `scripts/notification-server-watchdog` monitors the server and, after a lost connection, restarts that exact process: an already-owned D-Bus name cannot be handed to another daemon at runtime.
 
Only one notification server can own this name on the user session bus. Quickshell does not displace the current owner: if Dunst or Plasma registered first, Quickshell cannot receive external notifications. To use Quickshell notification cards in KDE Plasma, disable the built-in **Notifications** entry in **System Tray Settings → Entries → System Services**, then log out and back in; also disable Dunst autostart if it is installed. After login, verify the owner with `busctl --user status org.freedesktop.Notifications`; the `Comm` field should identify `quickshell`. Do not terminate the entire `plasmashell` process as a normal setup step.

Discover's “Updates available” banner is an external freedesktop.org notification, not a separate System OSD mode. When Quickshell owns the D-Bus name and Discover sends the event through this interface, it is rendered as a regular notification card and uses the Notifications settings; there is no separate entry for it under System OSD settings. Clicking a card first invokes the sender-provided `default` action, which messaging apps can use to open the originating chat or conversation. If no default action exists, the shell executes the sender’s resolved `DesktopEntry`; matching by `appName` is allowed only for a unique observed sender or exact installed application name. Ambiguous names never launch an arbitrary application.

A QML reload keeps tracked notifications in memory. A full process restart destroys the D-Bus notification objects; they are not restored from disk. Notification history is also limited to the current session. `replacesId` updates an existing notification instead of creating a duplicate. DND preferences — the main switch and per-app rules — are saved in the profile, while the observed sender catalog remains temporary.

## Developer checks

Run the regression checks from the project root:

```sh
bash CHECK.sh
```

Some QML checks require Quickshell. When the runtime is unavailable, the relevant check is reported as `SKIP`; it is not counted as executed.

To profile a running shell in an active KDE/Wayland session:

```sh
scripts/diagnostics/profile-quickshell-runtime --duration 60 --memory-detail
```

The script only reads `/proc`: it reports Quickshell process CPU usage, combined RSS and process/thread counts for still-attached descendants, the largest processes in the peak-count snapshot, and the busiest Quickshell threads. Main-process CPU is calculated from counter deltas between consecutive samples; collecting per-thread statistics cannot alter that calculation. It uses the kernel monotonic clock so profiler work does not accumulate sampling drift. Summed RSS may count shared memory pages more than once. It does not change settings or signal the shell. When several instances are running, pass `--pid PID`.

The optional `--memory-detail` flag reads `/proc/PID/smaps_rollup` once after CPU timing ends and reports final process-tree PSS, private/shared memory, and SwapPss. This map walk is excluded from the measured CPU interval; unavailable `smaps_rollup` files are counted separately.

## License

MIT — see [`LICENSE`](LICENSE).

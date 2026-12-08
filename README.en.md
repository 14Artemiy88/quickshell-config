# quickshell-widgets

[Русский](README.md) | [**English**](README.en.md)

**A customizable desktop shell built with Quickshell for Linux and Wayland.**

Widgets, a dashboard, a launcher, and notifications come together in one shell. Shape the look, layout, and behavior of each module around your workflow — from compact indicators to a dashboard full of useful shortcuts.

`Widgets` · `Dashboard` · `Launcher` · `Notifications` · `Profiles & Themes`

## Features

| Area | What's included |
|---|---|
| **Widgets** | Clock and date, CPU and RAM, running apps, network traffic and connections, volume and audio streams, CAVA, weather, calendar notes, timers and alarms, Player, and Mopidy. |
| **Dashboard** | Today, System, Network, Weather, and Media cards. Change their visibility, order, and size; the grid adapts to the available space. DND controls and notification history are built in. |
| **Launcher** | Launch apps and commands, switch windows, browse the clipboard, control power and network, explore packages and projects, use Pass, or calculate. Includes custom actions, favorites, search, a command palette, and emoji/Unicode pickers. |
| **Notifications** | Popup cards, session-only recent notification history, per-app Do Not Disturb rules, and on-screen indicators for volume, media, and DND. |
| **Settings** | Searchable settings, keyboard shortcuts, named profiles, and color themes. Configure typography, colors, sizes, positions, scaling, and animations — including per-module options. |
| **Interaction** | Drag and drop to reorder items in Settings, Launcher, Dashboard, Player, Timer, and Mopidy queues. |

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

## User data

Settings, profiles, and secrets are stored separately from the installed shell files — by default in `~/.config/quickshell-widgets/`. Calendar notes and marks are stored in `~/.local/share/quickshell-widgets/` (respecting `XDG_DATA_HOME`). Updating the project files should therefore leave user settings intact. The weather token is kept in a separate local secrets file.

## Developer checks

Run the regression checks from the project root:

```sh
bash CHECK.sh
```

Some QML checks require Quickshell. When the runtime is unavailable, the relevant check is reported as `SKIP`; it is not counted as executed.

## License

MIT — see [`LICENSE`](LICENSE).

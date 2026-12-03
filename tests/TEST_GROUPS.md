# Test layout

Shell regression tests are grouped by the subsystem or shared area they exercise. `CHECK.sh` remains the single entry point and registers every `test_*.sh` file exactly once.

| Directory | Scope |
|---|---|
| `animation/` | Animation lifecycle, transitions, geometry, and motion behavior |
| `appearance/` | Global appearance, borders, fonts, color, and scale behavior |
| `audio/` | Audio, volume, players, Mopidy, MPRIS, MPV, CAVA, and media controls |
| `calendar/` | Calendar presentation, navigation, notes, and date state |
| `dashboard/` | Dashboard cards, adaptive layouts, history, and media integration |
| `hotkeys/` | Hotkey routing, KDE lifecycle, and keyboard interaction |
| `infrastructure/` | CI, CHECK runner, test inventory, and shared QML runtime/staging contracts |
| `launcher/` | Launcher search, navigation, actions, projects, and wallpaper behavior |
| `notifications/` | Notification rendering, markup, queue, history, and DND behavior |
| `runtime/` | Shared script/environment entry points and runtime path behavior |
| `settings/` | Settings pages, profiles, persistence, controls, and configuration behavior |
| `shared-ui/` | Shared UI primitives and cross-module widget contracts |
| `storage/` | Storage paths, migrations, cleanup, and file relocation |
| `system-monitor/` | CPU, Top Apps, network, system-monitor collectors, and diagnostic tooling |
| `timer/` | Timer presentation, controls, state, daemon, and presets |
| `weather/` | Weather providers, cache, validation, presentation, and settings |

QML functional suites are grouped independently under `qml/<subsystem>/`. The `qml/lib/` directory contains shared QML assertion helpers. QML suites are named after the behavior they cover; release versions and temporary migration batch names are not part of test paths or result markers. Shell test filenames follow the same behavior-first naming rule.

Run the complete registered suite with:

```bash
bash CHECK.sh
```

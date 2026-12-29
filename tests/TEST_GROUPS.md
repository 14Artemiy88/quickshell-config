# Test layout

Shell regression tests are grouped by the subsystem or shared area they exercise. `CHECK.sh` remains the single entry point and registers every `test_*.sh` file exactly once.

| Directory | Scope |
|---|---|
| `animation/` | Animation lifecycle, transitions, geometry, and motion behavior |
| `appearance/` | Global appearance, borders, fonts, color, and scale behavior |
| `audio/` | Audio/volume, CAVA, and shared media-control contracts |
| `bar/` | Informational Bar status providers, keyboard-layout events, package-update counts, KDE Plasma TaskManager window models including optional current-virtual-desktop filtering, click-to-activate support, and native TaskManager QIcon rendering plus desktop-entry theme/path icon fallback, Gmail unread-badge overlap geometry, seven dedicated Bar settings pages with immediate on-disk persistence plus independent profile Save/Reset scopes, vertical custom-widget text layout, executable-command preflight with visible errors, bounded UTF-8 stdout chunk accumulation and discard-only stderr streaming for custom widgets, script-only dynamic data with profile-JSON-owned icon/label/color/tooltip/actions, a remaining-window-height JSON editor with its own scrollbar, and independent side-aware PopupWindow tooltips outside the Bar surface, visibility and frame controls, including the native StatusNotifier system tray with recursively rendered QML menus themed from the active project palette, repeated-click menu toggling, configurable horizontal item insets and symmetric vertical content insets with content-aware width/height, animated hiding of menu-only settings while the tray is disabled, consistent font family/size for labels, checkbox marks and submenu arrows, literal plain-text rendering of external DBusMenu labels, text-accent-only hover, orientation-aware X/Y popup offset, no hover popup, and a separate tray/status divider, profile-backed application icon size and size-aware horizontal/vertical overflow capacity, Gmail unread-count typography outline, profile-backed widget ordering, independent profile-backed separator entities that can be added, removed and reordered alongside Bar widgets, with legacy per-block separator migration and horizontal/vertical placement, animated layout geometry, shared module geometry/Smart Editing integration including zero-as-auto Bar thickness, and the KWin desktop-entry permission helper for running-application lists, monitor-aware window activation, KWin script fallback on Plasma QML API gaps, and minimized-window restoration |
| `calendar/` | Calendar presentation, navigation, read-only event viewing, right-click editing with independent date notes and one-time timer comments, compact two-section note/timer editor with inline note actions and unboxed timer rows, collapsed timer form opened on demand, inline time/duration controls with Timer-matched wheel and middle-click behavior, inline timer delete/discard action, configurable title-row mark-day icon, marked dates, shared one-time Timer schedule projection and controls, and date state |
| `dashboard/` | Dashboard cards, adaptive layouts, history, and media integration |
| `gmail/` | Gmail OAuth authorization, token refresh, unread-count API polling, cached status, and local credential security |
| `hotkeys/` | Hotkey routing, KDE lifecycle, keyboard interaction, Power Window action visibility, and one-time settings-profile migrations |
| `infrastructure/` | CI, CHECK runner, test inventory, and shared QML runtime/staging contracts |
| `launcher/` | Launcher search, navigation, actions, projects, wallpaper behavior, monitor identity, and display hotplug |
| `mopidy/` | Mopidy backend, queue, library, mixer, browsing, and presentation |
| `mouse/` | Configurable left/middle/right mouse actions and shared button dispatch |
| `notifications/` | Notification rendering, markup, queue, history, DND behavior, KDE NotificationServer ownership guidance, sender-application activation, and cross-layer Timer/Background recovery |
| `osd/` | System OSD presentations, independent concurrent surfaces across simultaneous events, independent notification-card integration per Volume/Player/DND presentation, PipeWire/KDE output-device integration and recovery, suspend/resume handling, timeout indicators, and presentation-specific timing |
| `player/` | Player, MPRIS, MPV, DeaDBeeF, Jitsi/browser metadata, artwork, active playerctl-default fallback when configured sources are paused, and backend pause-state detection |
| `runtime/` | Shared script/environment entry points and runtime path behavior |
| `settings/` | Settings pages, profiles, persistence, controls, configuration behavior, and visual presentation (including disabled modules, redundant field-tooltip cleanup, shared tooltip presentation, and Bar frame-level nested dirty-state isolation) |
| `shared-ui/` | Shared UI primitives, cross-module widget contracts, and the per-monitor Bottom stacking surface |
| `storage/` | Storage paths, migrations, cleanup, file relocation, and write-frequency contracts |
| `system-monitor/` | CPU, Top Apps, network, system-monitor collectors, benchmarking, and live Quickshell runtime profiling |
| `time/` | Clock module presentation and interaction tests |
| `timer/` | Timer presentation, controls, options-popup selection/switching, state, daemon, presets, persistent one-time/weekly schedule, and shared Calendar schedule synchronization |
| `weather/` | Weather providers, cache, validation, presentation, monochrome accent/custom-tinted SVG icon mapping, settings navigation from provider placeholders, compact attribution links, and settings |

QML functional suites are grouped independently under `qml/<subsystem>/`. Bar model and provider lifecycle suites live in `qml/bar/`; OSD suites live in `qml/osd/`; Mopidy QML suites live in `qml/mopidy/`, separate from the volume/audio suites in `qml/audio/`; Launcher wallpaper preference/session restore, monitor-resolution/hotplug, and live-screen focus migration coverage lives in `qml/launcher/`; Player per-backend cover visibility and legacy-profile normalization coverage lives in `qml/player/`. The `qml/lib/` directory contains shared assertion helpers and text utilities (`includesText`, `countLiteral`). Every suite imports the helper through `../lib/TestAssertions.js`, resets its counters with one `Test.begin()`, and reports a stable result from `Test.finish()`. Keep scenario-specific fixtures local; share a fixture only when its data shape and semantics are genuinely identical. QML suites are named after the behavior they cover; release versions and temporary migration batch names are not part of test paths or result markers. Shell test filenames follow the same behavior-first naming rule.

Run the complete registered suite with:

```bash
bash CHECK.sh
```

Version-neutral naming is enforced by the grouping guard: test filenames, QML suite paths, and QML result markers must not embed release numbers (including `vNNNN` or bare numeric version suffixes). Keep historical compatibility coverage only when it verifies a real supported behavior or data format; do not retain release-count snapshots as tests.

Cross-layer Bash/QML coverage decisions are documented in `TEST_COVERAGE_MATRIX.md`.
Repeated Bash assertions and overlap decisions are documented in `BASH_TEST_COVERAGE_AUDIT.md`.
The QML runner lifecycle, shutdown contract, and mock-runtime coverage are documented in `QML_RUNNER_AUDIT.md`.
Storage hot-path write locations and persistence policy are documented in `STORAGE_WRITE_AUDIT.md`.
Keep the layers when they cover different contracts (for example, shell-level storage/CLI behavior versus QML state transitions). Avoid QML tests that inspect Bash test source or duplicate the global CHECK inventory guard.

Text-related settings use `SettingsTextGroup` as the shared framed fieldset and
`SettingsTextStyleEditor` for the common optional controls (font family, size, color,
and X/Y placement). A consumer binds only the properties that actually exist
in its Config schema; do not create duplicate persistence keys just to fill an
unused row. Calendar title, weekday, and day typography are the first migrated
consumers.


Icon controls use `SettingsIconStyleEditor` for the common optional glyph, size, color, X/Y placement, and visibility fields. Consumers bind only the Config properties that exist for a given icon; the editor owns normalization, profile/Reset refresh, search metadata, and save behavior.

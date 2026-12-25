# Test layout

Shell regression tests are grouped by the subsystem or shared area they exercise. `CHECK.sh` remains the single entry point and registers every `test_*.sh` file exactly once.

| Directory | Scope |
|---|---|
| `animation/` | Animation lifecycle, transitions, geometry, and motion behavior |
| `appearance/` | Global appearance, borders, fonts, color, and scale behavior |
| `audio/` | Audio/volume, CAVA, and shared media-control contracts |
| `bar/` | Informational Bar status providers, keyboard-layout events, package-update counts, KDE Plasma TaskManager window models, profile-backed widget ordering, animated layout geometry, shared module geometry/Smart Editing integration, and the KWin desktop-entry permission helper for running-application lists |
| `calendar/` | Calendar presentation, navigation, read-only note viewing, right-click note editing, marked dates, and date state |
| `dashboard/` | Dashboard cards, adaptive layouts, history, and media integration |
| `gmail/` | Gmail OAuth authorization, token refresh, unread-count API polling, cached status, and local credential security |
| `hotkeys/` | Hotkey routing, KDE lifecycle, and keyboard interaction |
| `infrastructure/` | CI, CHECK runner, test inventory, and shared QML runtime/staging contracts |
| `launcher/` | Launcher search, navigation, actions, projects, wallpaper behavior, monitor identity, and display hotplug |
| `mopidy/` | Mopidy backend, queue, library, mixer, browsing, and presentation |
| `mouse/` | Configurable left/middle/right mouse actions and shared button dispatch |
| `notifications/` | Notification rendering, markup, queue, history, DND behavior, KDE NotificationServer ownership guidance, sender-application activation, and cross-layer Timer/Background recovery |
| `osd/` | System OSD presentations, independent concurrent surfaces across simultaneous events, independent notification-card integration per Volume/Player/DND presentation, PipeWire/KDE output-device integration and recovery, suspend/resume handling, timeout indicators, and presentation-specific timing |
| `player/` | Player, MPRIS, MPV, DeaDBeeF, Jitsi/browser metadata, and artwork |
| `runtime/` | Shared script/environment entry points and runtime path behavior |
| `settings/` | Settings pages, profiles, persistence, controls, configuration behavior, and visual presentation (including disabled modules, redundant field-tooltip cleanup, and shared tooltip presentation) |
| `shared-ui/` | Shared UI primitives, cross-module widget contracts, and the per-monitor Bottom stacking surface |
| `storage/` | Storage paths, migrations, cleanup, file relocation, and write-frequency contracts |
| `system-monitor/` | CPU, Top Apps, network, system-monitor collectors, benchmarking, and live Quickshell runtime profiling |
| `time/` | Clock module presentation and interaction tests |
| `timer/` | Timer presentation, controls, options-popup selection/switching, state, daemon, presets, and persistent schedule |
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

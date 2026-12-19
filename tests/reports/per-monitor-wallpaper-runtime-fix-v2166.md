# Per-monitor wallpaper runtime feedback fixes — v2166

## User-observed issue

The user tested v2165 in KDE Plasma and confirmed:

- Settings search highlighting works.
- The physical target frame appears and follows the selected monitor.

The user reported two refinements:

1. The frame sat farther inside the monitor edge than desired.
2. Quickshell logged repeated warnings at `Launcher.qml:2828`: `TypeError: Cannot read property 'running' of undefined`.

## Root cause and changes

### Catalogue Process warning

`wallpaperCatalogProcess` is a QML `id` declared in the same component as its `onExited` handler. An `id` is available as a lexical identifier, but it is not exposed as a property on `root`. The old expression `root.wallpaperCatalogProcess.running` therefore dereferenced an undefined value whenever the exit guard ran.

The handler now reads `wallpaperCatalogProcess.running` directly. The existing pure `shouldAcceptWallpaperCatalogExit()` generation/loading/completed-generation guard and all response/error ordering remain unchanged. A QML regression assertion now requires the lexical id and explicitly rejects the invalid root-property expression.

### Target frame inset

The overlay rectangle's `anchors.margins` changed from 8px to 4px. The 4px accent border, 140ms opacity transition, per-screen ShellRoot surfaces, exact connector matching, `WlrLayer.Overlay`, empty input mask and `focusable: false` are unchanged.

## Validation

- `tests/launcher/test_launcher_wallpaper_scripts.sh`: PASS.
- `tests/launcher/test_launcher_wallpaper_restore.sh`: PASS.
- `tests/launcher/test_launcher_wallpaper_screen_identity.sh`: PASS.
- `tests/launcher/test_launcher_wallpaper_directory_overrides_settings.sh`: PASS.
- `tests/infrastructure/test_launcher_wallpaper_preferences_qml_suite.sh`: source/registration PASS; actual QML execution SKIP because Quickshell/`qs` is unavailable.
- `tests/launcher/test_launcher_integration.sh`: PASS.
- `tests/launcher/test_launcher_accessible_mode_and_wallpaper_controls.sh`: PASS.
- Test inventory consistency: 739/739.
- CI coverage: 739/739.
- Test audit inventory: PASS.
- `bash -n` on the modified infrastructure test and wallpaper script test: PASS.

The target KDE runtime retest of the 4px inset and absence of warnings is still pending. The user's v2165 confirmation is recorded as partial runtime evidence only; it does not claim hotplug, pointer click-through, apply isolation or full persistence acceptance for v2166. Full CHECK remains deferred to v2200.

## Scope

Only the catalogue Process id reference, target-frame inset, corresponding regression assertions, release notes, test matrix and roadmap changed. No wallpaper worker/backend, settings/profile data, dependencies, process count or README files changed.

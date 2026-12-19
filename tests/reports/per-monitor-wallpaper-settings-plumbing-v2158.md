# Per-monitor wallpaper directory settings plumbing — v2158

## Implemented

`launcherWallpaperDirectoryOverrides` is now an additive profile setting with an empty-object default. `Config.qml` exposes it as a `var`; `SettingsPersistence.snapshotObject()` deep-clones valid plain maps and falls back to an empty map for malformed or non-serializable values. System-visual profile apply clones and replaces valid maps rather than retaining an aliased profile object, and resets malformed values to `{}`.

Launcher page Reset includes the map. The reset path clones profile data and supplies the default empty map for profiles that predate this field. The existing `launcherSearch` Wallpapers subtab and its `SettingsGroup.changeKeys` both own the new field for dirty/save tracking. Sparse profile serialization already represents map-key deletions with `__profile_replace__`, so deleting a connector entry does not cause it to reappear after profile expansion.

The settings schema remains version 7. The global `launcherWallpaperDirectory` retains its previous behavior.

## Explicitly not implemented

- No per-output effective-directory resolver or connector-key normalization.
- No change to `Launcher.qml` catalog request directory or generation handling.
- No per-monitor directory editor in Settings.
- No wallpaper store schema or Plasma/`swww` backend changes.

## Regression coverage

- Bash structural test: `tests/launcher/test_launcher_wallpaper_directory_overrides_settings.sh`.
- QML suite additions in `tests/qml/launcher/wallpaper_preferences.qml`: independent defaults, snapshot clone, sparse map replacement and deletion, apply clone, malformed input fallback, profile Reset clone and legacy missing-key fallback.
- The existing QML suite wrapper verifies two cases are registered. Actual QML execution is skipped when Quickshell is unavailable.

## Next

v2159 implements pure normalization and exact connector lookup/effective-directory helpers, without yet switching the live catalogue process.

# Per-monitor wallpaper directory cross-module audit — v2163

## Scope

Audit the completed v2156–v2162 implementation across Launcher selection,
Settings, profile persistence, catalogue scanning, wallpaper application,
restore behavior, and per-monitor preference data. This is an audit/acceptance
release: no production QML, JavaScript runtime, shell worker, backend, or data
schema changes were required.

## Findings

### Selected output and catalogue lifecycle

- `wallpaperSelectedScreenName` is the stable connector identity selected by the
  user. Its change handler forces a new catalogue generation even if two
  outputs happen to use the same directory; the catalogue is also refreshed
  when `Quickshell.screens` changes while the wallpaper picker is active.
- `expandedWallpaperDirectory()` delegates to
  `effectiveWallpaperDirectory()` with the current override map, live screen
  list, selected connector, unchanged global fallback, and home directory.
- Global-directory and override-map notifications request a reload only when
  the effective requested path has changed. Editing an unrelated monitor's
  override does not force a redundant scan for the selected monitor.
- The single existing `wallpaperCatalogProcess` invokes the existing
  `scripts/launcher_wallpapers` worker with the requested directory and a
  generation token. No per-monitor QML process or new worker was introduced.
- Response and process-exit generation predicates run before catalogue state
  mutation, so stale output cannot replace the current list or publish an old
  failure over a newer successful response.

### Settings and profile lifecycle

- The existing Launcher → Search → Wallpapers group owns both the global
  fallback and `launcherWallpaperDirectoryOverrides` in its save/reset scope.
- Connected unique connector fields, disconnected retained entries, and
  non-actionable ambiguous/unnamed states are derived from the live screen
  inventory. Screen topology changes refresh the Settings inventory.
- Edits replace the map immutably and use the existing Settings save operation.
  Profile snapshot/apply/reset, sparse map deletion, and legacy `{}` fallback
  were covered in v2158/v2162 and rechecked in this audit.
- Settings schema remains v7; wallpaper preference data remains v1.

### Application backend and restore

- `applyWallpaper()` re-resolves the selected connector against the live screen
  list immediately before queueing an apply. Missing or ambiguous identities
  fail safely instead of using a stale target.
- The existing apply Process passes the image path and connector name to
  `scripts/set_wallpaper`; the positional screen index remains only a legacy
  hint. Plasma resolves the output with `screenForConnector()` and refuses an
  unresolved target instead of falling back to another monitor. The existing
  non-Plasma `swww --outputs` behavior remains unchanged.
- Plasma-native wallpaper restore suppression remains in place. Non-Plasma
  restoration continues through the existing serialized restore queue.
- Favorites remain keyed by complete image path; recent usage, random exclusion,
  and applied/restore state remain connector-scoped. No preference data schema
  or cross-monitor migration behavior changed.

## Automated validation

- `tests/launcher/test_launcher_wallpaper_scripts.sh`: PASS — two-directory
  isolation, missing-override no-fallback, output-specific Plasma and swww
  backend arguments, argv-safe paths.
- `tests/launcher/test_launcher_wallpaper_restore.sh`: PASS.
- `tests/launcher/test_launcher_wallpaper_screen_identity.sh`: PASS.
- `tests/launcher/test_launcher_wallpaper_directory_overrides_settings.sh`:
  PASS.
- `tests/infrastructure/test_launcher_wallpaper_preferences_qml_suite.sh`:
  PASS for source/registration guards; runtime QML execution SKIP because
  Quickshell is unavailable in this environment.
- `tests/infrastructure/test_check_test_inventory_consistency.sh`: PASS,
  739/739.
- `tests/infrastructure/test_ci_test_coverage.sh`: PASS, 739/739.
- `tests/infrastructure/test_test_audit_inventory.sh`: PASS; no missing,
  unregistered, or multiply registered test scripts and no exact source
  duplicate groups.
- QML duplicate scan: 133 production QML files, 6,458 collected declarations,
  zero duplicate candidate groups.
- Shell syntax checks and archive validation: PASS.

The complete `CHECK.sh` was not run; full CHECK remains scheduled for v2200.

## Live acceptance limitation

A live KDE Plasma session with two physical monitors is not available in this
build environment. Therefore physical output isolation, Plasma ScreenPool
mapping, reconnect/hotplug behavior, and the native wallpaper persistence check
have **not** been marked as passed. The detailed manual procedure is
`tests/launcher/LAUNCHER_WALLPAPER_DIRECTORY_ACCEPTANCE.md` and must be completed
on the target KDE system before treating runtime acceptance as verified.

## Release impact

- Production runtime behavior: unchanged.
- Backend scripts and process count: unchanged; one catalogue worker remains.
- Settings schema: v7, unchanged.
- Wallpaper data schema: v1, unchanged.
- New dependencies: none.

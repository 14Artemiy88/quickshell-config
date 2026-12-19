# Per-monitor wallpaper directories — v2162 regression report

## Scope

v2162 completes the automated regression layer for the per-monitor wallpaper-directory work introduced in v2156–v2161. The implementation remains profile-backed and connector-specific; this release adds no second catalogue worker, no backend changes, no new settings page, and no additional persistence schema.

## Changes

- Added `LauncherWallpaperPicker.isWallpaperCatalogResponseCurrent(response, pendingGeneration)`. The helper accepts only an object with an items array and a present, numeric, non-negative integer generation matching the current pending generation. Missing, null, empty, non-integer, malformed, array-shaped and stale response tokens are rejected.
- Added `LauncherWallpaperPicker.shouldAcceptWallpaperCatalogExit(...)` for the corresponding process-exit race. An exit can publish an error only while the same generation is pending and loading, the Process is no longer running, and no response for that generation has already been accepted.
- Wired the existing `Launcher.qml` response and `wallpaperCatalogProcess.onExited` paths through those helpers. The existing single `wallpaperCatalogProcess` remains the only catalogue worker.
- Extended `test_launcher_wallpaper_scripts.sh` with two different monitor directories. Each response is checked for its exact generation, canonical directory, complete file list and path containment, including files sharing a basename across different directories.
- Added a missing per-monitor directory case while a global fallback directory contains an image. The worker must return `directory-not-found` and an empty list for the missing override, proving that an invalid override is not silently replaced with the global catalogue.
- Expanded `wallpaper_preferences.qml` to six cases. The new cross-directory case verifies full-path favorites, connector-specific recent history and random selection, independent applied/restore targets, and wallpaper data schema v1. Generation tests now cover current/stale/missing/null/array/fractional responses, replaced-process exits and exits after an accepted response.
- Added an explicit test assertion that the settings schema remains v7. Existing snapshot cloning, sparse whole-map replacement, profile apply, Launcher Reset, legacy-profile fallback and dirty/save-scope checks remain active.
- Updated `tests/TEST_COVERAGE_MATRIX.md` and the current roadmap.

## Validation

| Check | Result |
|---|---|
| `test_launcher_wallpaper_directory_overrides_settings.sh` | PASS |
| `test_launcher_wallpaper_scripts.sh` (including two directories and missing override) | PASS |
| `test_launcher_wallpaper_restore.sh` | PASS |
| `test_launcher_wallpaper_screen_identity.sh` | PASS |
| `test_launcher_integration.sh` | PASS |
| `test_launcher_accessible_mode_and_wallpaper_controls.sh` | PASS |
| `test_launcher_wallpaper_preferences_qml_suite.sh` source/registration guard | PASS; runtime SKIP |
| LauncherWallpaperPicker source-runtime smoke | 24 assertions PASS |
| Bash syntax checks for touched shell scripts and catalogue worker | PASS |
| QML delimiter/source checks | PASS |
| Test audit inventory | PASS |
| Categorized test inventory | 739/739 |
| CI test coverage | 739/739 |

The six-case QML suite is registered and statically checked but was not executed because `quickshell` / `qs` is unavailable in this environment. The Node source-runtime smoke used the already-installed runtime for a one-off validation; no dependency or test requirement was added to the project.

## Unchanged contracts

- The settings snapshot schema remains v7.
- The wallpaper preference-data schema remains v1; favorites remain keyed by full image path, while usage and applied state remain scoped by connector.
- Global `launcherWallpaperDirectory` remains the fallback only when no usable exact connector override is available. A configured but unavailable override path reports a catalogue error rather than silently changing directories.
- The existing catalogue worker, Plasma connector targeting, swww `--outputs` behavior, and wallpaper restore ownership are unchanged.

## Not performed

- Full `CHECK.sh` is intentionally deferred to v2200.
- Live Quickshell/QML runtime and KDE two-monitor acceptance were not possible in this environment; those are the purpose of v2163.

# v2160 — per-monitor wallpaper catalogue switching

## Implementation

The wallpaper catalogue path in `components/launcher/Launcher.qml` now delegates to `LauncherWallpaperPicker.effectiveWallpaperDirectory()`. The resolver receives the saved override map, the live `Quickshell.screens` collection, `wallpaperSelectedScreenName`, the existing global `launcherWallpaperDirectory`, and `$HOME`. The helper still requires a unique live connector and uses the canonical connector string for exact map lookup. An unavailable, unnamed or ambiguous selection therefore falls back to the global directory rather than borrowing a model name or synthetic label.

The current catalogue process remains the only process. Selecting another output while the wallpaper picker is active forces a fresh request generation, even when both outputs share a directory. Display topology changes also invalidate the request because a selected connector can disappear or become uniquely resolvable again. Global directory and override-map change signals ask the loader to compare the newly effective path; a request is restarted only when that path differs from the current request/catalogue.

Catalogue output is now parsed and checked against `wallpaperCatalogPendingGeneration` before any catalogue entries, error, loaded or loading state is modified. Empty and malformed output is ignored because it has no trustworthy generation identity and may be a delayed completion from a cancelled process. The worker's normal contract always emits a JSON object containing the supplied generation, including missing-directory errors. Process exit failures are also guarded so that an old cancelled run cannot overwrite a newer running or completed request.

The global directory remains the fallback and its expansion semantics remain in the shared pure helper. `scripts/launcher_wallpapers`, wallpaper preference data schema v1, favorites, per-output usage/applied records, Plasma D-Bus targeting, Niri `swww --outputs` behavior and restore ownership are unchanged. The Settings editor is intentionally not part of this release.

## Validation

- `tests/infrastructure/test_launcher_wallpaper_preferences_qml_suite.sh`: PASS; four-case suite registration, source wiring, generation guards and single-worker count are verified. Actual QML runtime: SKIP — Quickshell is unavailable.
- `tests/launcher/test_launcher_wallpaper_screen_identity.sh`: PASS.
- `tests/launcher/test_launcher_wallpaper_scripts.sh`: PASS, including path handling, JSON escaping, missing-directory error response, Plasma and Niri backend argument safety.
- `tests/launcher/test_launcher_wallpaper_restore.sh`: PASS.
- Isolated JavaScript runtime smoke for selected connector overrides, global fallback, ambiguous identity and retained disconnected keys: 5/5 assertions PASS.
- Launcher QML delimiter check, exact test-audit inventory, test-inventory consistency and CI coverage: PASS; 739/739 categorized shell tests are registered exactly once.
- Full CHECK and KDE runtime acceptance are not run.

## Manual acceptance still required (v2163)

1. With two Plasma outputs and distinct profile overrides, open `>wallpaper`, choose each output, and verify that each catalogue shows only files from its configured directory.
2. Change the selected output rapidly while catalogue scans are in flight; the final visible catalogue must correspond to the latest selected output, never an earlier response.
3. Disconnect the selected output or make its connector unavailable; the catalogue must use the global directory. Reconnect it and verify its exact connector override is used again.
4. Set an override to a missing directory; the catalogue must report its directory error and must not silently display the global catalogue.
5. Confirm favorites remain shared by image path, while recent/applied usage remains associated with the selected connector. Applying a wallpaper must still target the selected output through the existing backend.
6. Confirm only one catalogue worker is launched, and no backend or restore process is spawned merely by browsing/switching the catalogue.

No live KDE/Quickshell runtime validation was possible in this build environment.

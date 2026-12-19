# Per-monitor wallpaper directory overrides — stage closure v2164

## Closure decision

The implementation stage introduced in v2156 is closed from a source and
automated-regression perspective. Per-monitor wallpaper directory overrides
are wired through configuration, profiles, Launcher catalogue selection,
Settings editing, generation/race protection, connector-based apply targeting,
and connector-scoped preference data.

This closure does **not** claim physical runtime acceptance. The two-monitor
KDE Plasma checklist remains an external acceptance requirement and must be
completed on the target desktop before treating monitor-to-connector mapping,
physical output isolation, hotplug/reconnect, and Plasma-native wallpaper
persistence as verified.

## Final implementation contract

- `launcherWallpaperDirectoryOverrides` is an additive map from exact,
  case-sensitive connector names to directory paths. The global
  `launcherWallpaperDirectory` remains the fallback.
- Only unique, currently connected connector names can select an override or
  receive an editable connected-output row. Missing or ambiguous identities
  are never converted into model names or positional IDs.
- Disconnected and renamed connector keys are retained. An unavailable
  configured override reports its directory error; it is not silently
  replaced by the global catalogue.
- Catalogue changes reuse one existing `wallpaperCatalogProcess` and the
  existing `scripts/launcher_wallpapers` worker. Generation guards reject
  stale responses and stale process exits before catalogue state mutation.
- Settings edits use the existing Launcher Search → Wallpapers save/reset
  scope. Profile snapshots deep-clone the map; malformed values fall back to
  `{}`; sparse profile deletion uses whole-map replacement semantics; legacy
  profiles without the field inherit `{}`. Settings schema remains v7.
- Favorites remain keyed by full image path. Recent usage, random-selection
  history, and applied/restore state remain scoped by connector. Wallpaper
  preference data schema remains v1.
- Plasma application resolves the physical target by connector. The existing
  swww `--outputs` behavior, restore ownership and backend adapters remain
  unchanged. No process-per-monitor implementation or new dependency exists.

## Final test and evidence matrix

| Area | Evidence | v2164 closure status |
|---|---|---|
| Catalogue worker | `test_launcher_wallpaper_scripts.sh`: isolated directories, generation tags, missing-override error/no fallback, Plasma and swww targeting, argv-safe paths | PASS |
| Restore and identity | `test_launcher_wallpaper_restore.sh`, `test_launcher_wallpaper_screen_identity.sh` | PASS |
| Profile/config/save/reset | `test_launcher_wallpaper_directory_overrides_settings.sh` | PASS |
| Launcher integration/accessibility | `test_launcher_integration.sh`, `test_launcher_accessible_mode_and_wallpaper_controls.sh` | PASS |
| QML source and registration | `test_launcher_wallpaper_preferences_qml_suite.sh` | PASS; actual QML execution SKIP (Quickshell/`qs` unavailable) |
| Test inventory and CI wiring | `test_check_test_inventory_consistency.sh`, `test_ci_test_coverage.sh` | PASS; 739/739 |
| Test audit inventory | `test_test_audit_inventory.sh` | PASS |
| QML duplicate scanner fixtures/contract | `test_qml_duplicate_scan.sh` | PASS |
| QML duplicate report-only and cross-module audit | Attempted as part of the v2164 combined run; exceeded the command time limit and was terminated | No v2164 result; do not count as PASS |
| Production QML duplicate scan | v2163 report: 133 files, 6,458 declarations, 0 candidate groups | Carried forward from v2163; no production QML changed in v2164 |
| Physical two-monitor KDE behavior | `tests/launcher/LAUNCHER_WALLPAPER_DIRECTORY_ACCEPTANCE.md` | PENDING; must be performed on target KDE Plasma |
| Full CHECK | Project policy reserves it for v2200 | NOT RUN |

The automated tests run for this closure release were:

- `tests/launcher/test_launcher_wallpaper_scripts.sh`
- `tests/launcher/test_launcher_wallpaper_restore.sh`
- `tests/launcher/test_launcher_wallpaper_screen_identity.sh`
- `tests/launcher/test_launcher_wallpaper_directory_overrides_settings.sh`
- `tests/launcher/test_launcher_integration.sh`
- `tests/launcher/test_launcher_accessible_mode_and_wallpaper_controls.sh`
- `tests/infrastructure/test_launcher_wallpaper_preferences_qml_suite.sh`
- `tests/infrastructure/test_check_test_inventory_consistency.sh`
- `tests/infrastructure/test_ci_test_coverage.sh`
- `tests/infrastructure/test_test_audit_inventory.sh`
- `tests/infrastructure/test_qml_duplicate_scan.sh`

The six-case wallpaper QML suite passed its source, delimiter and registration
guards; its runtime branch explicitly skipped because neither `quickshell` nor
`qs` is installed. The v2164 attempt to rerun `test_qml_duplicate_scan_report_only.sh` timed
out after the fixture scanner passed. The subsequent
`test_qml_duplicate_scan_cross_module_audit.sh` was not reached. Neither check
is represented as a v2164 pass.

## Runtime acceptance required on KDE

Complete `tests/launcher/LAUNCHER_WALLPAPER_DIRECTORY_ACCEPTANCE.md` on a KDE
Plasma session with two physical monitors and record:

- Plasma and Quickshell versions;
- exact connector names;
- per-step pass/fail, especially physical output isolation and reconnect;
- relevant Quickshell/Plasma logs for any failure.

Do not infer physical correctness from shell tests, source assertions, QML
registration, or connector-name simulation. If live acceptance finds a defect,
make the smallest targeted correction in the next candidate and rerun the
relevant tests. Otherwise retain the implementation unchanged.

## Release impact

v2164 is a documentation, test-matrix and roadmap closure release. It makes no
production runtime, backend, worker, process-count, dependency or persistence
schema changes. README files remain untouched and contain no release history.

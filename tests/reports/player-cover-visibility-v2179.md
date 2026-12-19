# Per-backend Player cover visibility — v2179

## Scope

Add a per-backend artwork visibility checkbox to the existing Player priority list. Each player backend owns its own `showCover` value; hiding one backend's artwork must behave exactly like a missing/unavailable cover and must not affect another backend.

## Implementation

- `playerPriority` entries now carry `{ id, enabled, showCover }`. All six known backends default to `showCover: true`.
- The `showCover` checkbox appears in the same row as the existing backend enable checkbox and is searchable by player name and artwork terms.
- The existing Player General dirty/save scope and Player Reset already own `playerPriority`; no new top-level Config key or profile schema migration was needed. Profile snapshots already deep-clone the complete array.
- `SettingsApplyTimerPlayer` uses `PlayerImage.normalizePriority()` to preserve the configured ordering, filter unknown/duplicate IDs, and default missing cover flags to visible.
- Player Reset normalizes the profile's priority array, including profiles without `playerPriority` and legacy entries without `showCover`.
- The shared `PlayerImage.isCoverEnabled()` policy is used by the main Player module, Dashboard Media card, and Player OSD. Each surface then uses its existing no-cover fallback. `SystemOsd` tracks the active media backend ID and reacts immediately when `Config.playerPriority` changes, including while an OSD is already visible. Backend enablement/priority is independent from cover visibility.
- Settings schema version remains unchanged; missing legacy `showCover` values are additive and default to `true`.

## Validation

- All 46 `tests/player/test_*.sh` tests: PASS.
- `tests/player/test_player_per_backend_cover_visibility.sh`: PASS; QML suite has four registered cases, actual runtime SKIP because Quickshell/`qs` is unavailable.
- Player artwork helper smoke: 7/7 PASS.
- Player Reset helper smoke: 2/2 PASS (legacy and sparse profiles).
- `tests/player/test_player_osd_media.sh` and `tests/osd/test_player_osd_fallback_icon_style.sh`: PASS. The OSD media image binding now reads a reactive `mediaCoverEnabled` property derived from the active backend and current `Config.playerPriority`, so changing the checkbox while the OSD is visible switches immediately to the fallback.
- Player OSD fallback style test: PASS.
- Test inventory and CI coverage: 740/740; test audit inventory: PASS.
- `tests/dashboard/test_dashboard_media_seek.sh` and `test_dashboard_media_playback_toggle.sh`: PASS when run independently. `test_dashboard_media_long_title_layout.sh` retains an unrelated baseline source-count mismatch (expected 7, finds 8), reproduced against untouched v2178. `tests/infrastructure/test_settings_subtab_dirty_scope_qml_suite.sh` also retains a baseline Timer General scope assertion failure, reproduced on untouched v2178; neither failure is caused by the Player cover change.
- Actual QML runtime rendering remains unverified in this environment because Quickshell/`qs` is unavailable. Full CHECK remains deferred to v2200.

The live KDE checklist is `tests/player/PLAYER_COVER_VISIBILITY_MANUAL_TESTS.md`.

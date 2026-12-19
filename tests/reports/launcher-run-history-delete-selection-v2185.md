# Launcher Run-history deletion selection lifecycle — v2185

## Changes

- Fixed the intermediate selection/scroll-to-first-row that remained after v2184. The Run `ListView` now receives selection only from the launcher's explicit selection lifecycle; its count-driven `currentIndex: count > 0 ? 0 : -1` binding was removed.
- Before replacing the JS-array `runResults` model during deletion, calculate and select the surviving neighbor in the old model. That neighbor is the row that will occupy the deleted row's slot after the replacement. The final post-removal index is then applied to the new model.
- Deletion no longer issues a second `positionViewAtIndex()` call. The surviving neighbor already occupies the deleted row's visible slot, so the current viewport is preserved rather than being moved after the model rebuild.
- Added pure `LauncherSelection.indexBeforeRemoval()` coverage for first, middle, last and only-row deletion, alongside the existing post-removal index cases.
- Strengthened the Launcher source guard to require preselection before `runResults` replacement, reject count-driven row-zero selection, and ensure the deletion path does not issue a second scroll. Expanded the KDE manual checklist for mouse and keyboard deletion while scrolled away from the top.

## Validation

- `tests/launcher/test_launcher_run_history_load_race.sh`: PASS.
- `tests/launcher/test_launcher_run_history_serial_writes.sh`: PASS.
- `tests/launcher/test_launcher_integration.sh`: PASS.
- `tests/launcher/test_launcher_item_radius_and_search_clear.sh`: PASS.
- `tests/launcher/test_launcher_keyboard_selection_and_focus_recovery.sh`: PASS.
- `tests/infrastructure/test_qml_delimiter_balance.sh`: PASS.
- Test inventory consistency: 742/742 registered exactly once: PASS.
- CI test coverage: 742/742: PASS.
- Test audit inventory: PASS.
- `bash -n CHECK.sh`: PASS.
- The existing launcher-calculator QML suite registers six cases and now checks both pre-removal anchoring and post-removal selection. Actual QML runtime execution remains SKIP because Quickshell/`qs` is unavailable in this build environment.

No history format, settings/profile schema, persistence writer, backend, dependency, README, or unrelated Launcher behavior changed. Full CHECK remains reserved for v2200; live KDE acceptance is still required to confirm the visible no-flash/no-scroll behavior.

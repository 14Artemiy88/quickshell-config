# Launcher Run-history deletion feedback — v2184

## Changes

- The Run-history delete cross now uses the existing destructive hover red `#ff6666`, matching the color already used by Settings destructive/reset controls. Its normal muted color, tooltip, accessible name, dimensions and click behavior are unchanged.
- Deletion now keeps the active row at the deleted entry's former index. Because the next row shifts into that position, it becomes selected; when the removed entry was last, the index clamps to the new last row (the previous entry). An empty result list gets `currentIndex = -1`.
- The preferred index is passed through `rebuildRunHistoryModel()` to `rebuildRunModel()` so the list is rebuilt once with the replacement selection, instead of briefly resetting to index 0 and then correcting it. The replacement row is positioned with `ListView.Contain`.
- The new pure `LauncherSelection.indexAfterRemoval()` helper validates/clamps indices and handles empty lists. The existing launcher-calculator QML suite now covers deleting a first, middle, last, and only row, including invalid and one-row bounds.
- Added source guards for red hover, propagation of the preferred index through the model rebuild, selected row restoration and scroll positioning. Extended the KDE manual checklist.

## Validation

- `tests/launcher/test_launcher_run_history_load_race.sh`: PASS.
- `tests/launcher/test_launcher_run_history_serial_writes.sh`: PASS.
- `tests/launcher/test_launcher_integration.sh`: PASS.
- `tests/launcher/test_launcher_item_radius_and_search_clear.sh`: PASS.
- `tests/launcher/test_launcher_keyboard_selection_and_focus_recovery.sh`: PASS.
- `tests/infrastructure/test_qml_delimiter_balance.sh`: PASS.
- Test inventory: 742/742, exactly once in `CHECK.sh`: PASS.
- CI coverage: 742/742: PASS.
- Test audit inventory: PASS.
- `bash -n CHECK.sh`: PASS.
- QML suite now registers six Run/calculator cases. Actual QML runtime execution is SKIP because Quickshell/`qs` is unavailable in the build environment.

No settings, profile, persistence schema, backend, dependencies, README, or unrelated Launcher behavior changed. Full CHECK remains reserved for v2200.

# Launcher Run-history stable ListModel — v2186

## Reported failure

The user tested v2185 and confirmed the original symptom remained: deleting a Run-history row briefly selected the first item and then moved to the intended neighbor. v2186 does not treat v2185 as accepted.

## Root cause

The Run `ListView` used `property var runResults: []` as its model. Each rebuild assigned a new JavaScript array (`root.runResults = result.map(...)`). This replaces the ListView model and causes Qt Quick to reset its current-item state. Setting `currentIndex` before replacement (v2185) did not preserve the current delegate through that model reset; after replacement, a temporary row-zero current item could still be observed before the intended selection was applied.

## Changes

- Introduced a persistent `ListModel` named `runResultsModel` and bound `runList.model` to it for the lifetime of the Launcher component.
- Converted the Run delegate from object-valued `modelData` access to explicit ListModel role properties (`command`, `source`). Right-arrow completion now reads `runResultsModel.get(currentIndex)`.
- Reworked deletion to copy and select the surviving next delegate (or the previous delegate when deleting the last row) before removing the deleted row through `runResultsModel.remove(index)`. After any optional shell-completion reinsertion, it resolves the final current index by the surviving command/source identity. The deletion path no longer invokes `rebuildRunModel()`, clears/repopulates the visible model, replaces the ListView model object, or calls `positionViewAtIndex()`.
- Preserved existing filtered shell-completion semantics. If the removed history command is independently available in `runCompletionModel` and still matches the active query, it is reinserted as a shell result at its normal fuzzy-score/order position. The history delete control therefore disappears while a legitimate shell suggestion may remain.
- Covered the asynchronous initial-load race. If a history deletion happens while the disk read is pending, the existing mutation journal still applies. When the read returns, the Run result list is reconciled by command/source identity with incremental `move`, `insert`, and `remove` operations; the selected command is retained instead of clearing and repopulating the ListModel.
- Updated source guards, the existing Launcher calculator QML case, the permanent KDE manual checklist, and the coverage matrix.

## Validation

- `tests/launcher/test_launcher_run_history_load_race.sh`: PASS.
- `tests/launcher/test_launcher_run_history_serial_writes.sh`: PASS.
- `tests/launcher/test_launcher_integration.sh`: PASS.
- `tests/launcher/test_launcher_item_radius_and_search_clear.sh`: PASS.
- `tests/launcher/test_launcher_keyboard_selection_and_focus_recovery.sh`: PASS.
- `tests/infrastructure/test_qml_delimiter_balance.sh`: PASS.
- Launcher test enumeration: 40 scripts. `test_launcher_animation_settings.sh` fails identically on the untouched v2185 baseline because it expects the absent `onTriggered: root.keepWindowDuringClose = false` fragment; this failure is unrelated. The broader Launcher loop did not complete because it timed out while running `test_launcher_async_search_race.sh`; therefore no all-Launcher-suite pass is claimed.
- Test inventory consistency: 742/742 registered exactly once: PASS; CI coverage: 742/742: PASS; test-audit inventory: PASS; `bash -n CHECK.sh`: PASS.
- Quickshell/`qs` is not installed in the build environment. The QML runtime suite and live Plasma rendering/animation cannot be claimed as tested here.

## Scope

No history file format, serializer, Config key, Settings/profile schema, dependency, backend, README, or unrelated Launcher behavior changed. Full CHECK remains reserved for v2200. v2186 is a candidate pending the user's KDE verification.

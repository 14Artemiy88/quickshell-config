# Launcher close lifecycle and Run history deletion — v2183

## Changes

### Search reset timing

- `hideLauncher()` now marks the query for reset instead of clearing it immediately.
- The close timer first releases `keepWindowDuringClose`, then schedules the reset after the PanelWindow is hidden.
- If the Launcher is reopened while its exit transition is still active, the pending reset is cancelled so a continuous session does not lose its query.
- When there is no retained close surface/animation, the reset is scheduled on the next QML event-loop turn after the hidden state is applied.

### Run history delete control

- Persisted history rows now show an accessible `HoverIconButton` with a delete affordance.
- Transient shell suggestions do not show the control.
- The action calls the existing `deleteRunHistory(index)` function, preserving mutation journaling and serialized persistence.
- The row body still copies the command into the search field; keyboard Delete and Ctrl+Delete behavior is unchanged.

## Validation

- `test_launcher_item_radius_and_search_clear.sh`: PASS.
- `test_launcher_run_history_load_race.sh`: PASS, including delete-button visibility/wiring assertions.
- `test_launcher_run_history_serial_writes.sh`: PASS.
- `test_launcher_apps_enter_activation.sh`: PASS.
- `test_launcher_async_focus_close_race.sh`: PASS.
- `test_launcher_async_search_race.sh`: PASS.
- `test_launcher_async_tab_data_races.sh`: PASS.
- `test_launcher_integration.sh`: PASS.
- Test inventory / CI coverage / test audit: PASS; full CHECK remains deferred to v2200.
- Actual QML runtime execution requires Quickshell and is not claimed by source guards.

## Manual KDE acceptance

See `tests/launcher/LAUNCHER_RUN_HISTORY_MANUAL_TESTS.md`.

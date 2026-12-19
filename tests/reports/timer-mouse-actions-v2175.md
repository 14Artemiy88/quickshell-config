# Configurable Timer mouse actions — v2175

## Scope

Add independent click-action preferences for Timer rows without changing the existing Timer daemon protocol, wheel behavior, or settings schema version.

## User-facing behavior

The existing Timer → Основные subtab now contains the **Действия мыши** group with independent ЛКМ, СКМ and ПКМ selectors. Every selector includes the explicit **Ничего** action.

Supported actions:

- `none` — consume the row click without running an action or dismissing the options card;
- `options` — open/close the options card for the clicked timer;
- `delete` — delete the clicked timer;
- `toggle_pause` — pause/resume the clicked timer;
- `random_color` — choose a color using the existing configured random-color mode/range;
- `restart` — restart the clicked timer's countdown using the existing `refresh` command;
- `increase_time` / `decrease_time` — adjust the clicked timer by the separately configured step.

Defaults preserve established behavior: left click opens/closes options, middle click deletes, and right click selects a random color. Mouse adjustment step accepts 1, 5 or 10 minutes and is visible only when at least one button is assigned an adjustment action. Wheel and Shift+wheel behavior remain unchanged.

Direct Timer row input and clicks routed through the fullscreen options overlay use the same `performTimerMouseAction()` dispatcher. Outside clicks still follow the existing options-card dismissal lifecycle.

## Persistence and compatibility

- Added Config/defaults: `timerMouseLeftAction`, `timerMouseMiddleAction`, `timerMouseRightAction`, `timerMouseAdjustStep`.
- Added profile snapshot, apply, schema normalization, Timer page Reset, legacy defaults and Timer main-subtab dirty/save scope.
- Invalid action IDs and steps are normalized safely; legacy profiles inherit the established click defaults.
- Existing settings schema version remains unchanged; no migration is required for additive defaults.
- No Timer daemon or backend changes, extra process, dependency, or README change.

## Validation

- All 57 `tests/timer/test_timer_*.sh` scripts: PASS across staged runs.
- All 11 focused `tests/timer/test_timer_options_*.sh` checks: PASS.
- `test_timer_options_selection_state.sh`: PASS.
- Timer Options QML source/registration guard: PASS; 18 cases registered. Actual QML runtime: SKIP because Quickshell/`qs` is unavailable in this environment.
- Timer mouse-action helper smoke: 8/8 PASS.
- Settings schema audit, section placement, control consistency, label spacing/icon editor and redundant-tooltip checks: PASS.
- Wheel adjustment and random-color range regressions: PASS.
- QML delimiter balance: PASS.
- Test inventory and CI coverage: 739/739; test audit inventory: PASS.
- `bash -n CHECK.sh scripts/timer`: PASS.
- `test_settings_persistence_field_coverage.sh` still reports three existing OSD profile fields (`notificationsDndOsdIntegrateWithNotifications`, `playerOsdIntegrateWithNotifications`, `volumeOsdIntegrateWithNotifications`). This same failure was reproduced on the pristine v2174 baseline; none of the new Timer fields is reported.
- Full CHECK was not run; it remains scheduled for v2200.

## Manual KDE acceptance

See `tests/timer/TIMER_MOUSE_ACTIONS_MANUAL_TESTS.md` for testing defaults, per-button remapping, Nothing, delete/pause/restart/random-color, 1/5/10-minute adjustments, profile persistence/reset, overlay routing, outside-click dismissal, and wheel independence.

## Release status

v2175 is a candidate. The last explicitly accepted stable base remains v2170 until the user confirms this release.

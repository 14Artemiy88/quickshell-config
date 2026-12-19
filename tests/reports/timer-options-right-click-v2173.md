# Timer Options target-aware right-click — v2173

## Behavior

Right-click retains its established Timer action: run `scripts/timer update_color` for the row under the pointer using the configured random-color mode and bounds.

When the options card is open:

- Right-click another timer: change that timer's color; leave the currently selected timer and its options card untouched.
- Right-click the timer whose options are open: change its color, then clear the selection using the existing frozen-anchor and animated close lifecycle.
- Right-click outside all timer rows: keep the existing outside-click dismissal behavior.

The direct row MouseArea and fullscreen options overlay both route through `TimerWidget.updateTimerColorFromRightClick(file)`. The same-target decision is exact and shared with the middle-click target predicate; middle-click still deletes, and left-click still switches options.

## Validation

- All 11 `tests/timer/test_timer_options_*.sh` tests: PASS.
- `tests/timer/test_timer_options_selection_state.sh`: PASS, including right-click wiring and ordering assertions.
- `tests/infrastructure/test_timer_options_selection_qml_suite.sh`: PASS for source/registration; suite has 14 cases. Actual QML runtime: SKIP because neither `quickshell` nor `qs` is available.
- Test inventory and CI coverage: 739/739. Test audit inventory: PASS. `bash -n CHECK.sh`: PASS.
- User live/KDE acceptance is pending.

No settings or persistence schema changes, new dependencies, README changes or timer backend changes.

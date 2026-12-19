# Timer Options — target-aware middle-click deletion (v2172)

## User-visible contract

When the Timer Options card is open, middle-clicking a timer row must delete the timer under the pointer without dismissing the options card for a different timer. Middle-clicking the timer whose options are currently open deletes that timer and closes its options card through the existing configured exit animation.

## Implementation

- Added `TimerOptionsSelection.shouldCloseOptionsForMiddleClick(selectedFile, clickedFile)`. It returns true only when both identities are non-empty and exactly equal.
- Centralized the delete command and pending-selection cleanup in `TimerWidget.removeTimerFromMiddleClick(file)`.
- The direct TimerWidget row MouseArea and the fullscreen Timer Options overlay now call that same function.
- The fullscreen overlay first resolves the timer row under the pointer. A middle-click on a timer is routed to the shared handler and returns without invoking outside-click dismissal.
- Deleting a non-selected timer leaves `selectedFile`, the open Timer Options card, its current data/color and its animation state untouched.
- Deleting the selected timer captures the existing close anchor and clears `selectedFile`. The established `onSelectedFileChanged` connection starts the normal animated close.
- Pending options for a timer being deleted are discarded. Left-click switching, right-click color change, middle-click outside timer rows, backend command syntax and timer persistence remain unchanged.

## Regression coverage

- `tests/timer/test_timer_options_selection_state.sh`: PASS.
- All ten `tests/timer/test_timer_options_*.sh` scripts: PASS.
- `tests/infrastructure/test_timer_options_selection_qml_suite.sh`: source/registration PASS; twelve cases registered. Actual QML execution SKIP because `quickshell` and `qs` are unavailable in this build environment.
- QML delimiter checks: PASS.
- `test_check_test_inventory_consistency.sh`: PASS, 739/739.
- `test_ci_test_coverage.sh`: PASS, all 739 tests wired exactly once.
- `test_test_audit_inventory.sh`: PASS.
- `bash -n CHECK.sh` and `bash -n scripts/timer`: PASS.

## Scope boundaries

No timer CLI/backend, daemon, persistence format, settings, dependency or process topology changed. The existing close-color snapshot and vertical-anchor behavior from v2171 are preserved. A live KDE mouse-interaction check remains useful because Quickshell runtime is unavailable in the build environment.

Manual scenarios 18–20 are appended to `tests/timer/TIMER_OPTIONS_SELECTION_MANUAL_TESTS.md`.

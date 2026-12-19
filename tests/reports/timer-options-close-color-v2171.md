# Timer options close-color regression — v2171

## Reported behavior

The Timer Options card closed normally after a click, but clicking the selected timer itself caused the card's timer label/action-icon fallback color to switch to the theme text color (white in the user's theme) while the exit animation was still visible. Outside-click dismissal did not show the same symptom because the selected timer remained bound until close completion.

## Root cause

The same-row toggle path clears `TimerWidget.selectedFile` immediately. `TimerOptions.onSelectedFileChanged` then calls `updateSelected()`, replacing `selected` with `null` before the exit animation ends. The visible card consequently lost the outgoing timer's color and rendered its fallback color.

## Fix

- Added `TimerOptionsSelection.captureClosingSelection()` to capture the outgoing selected timer data only when `selectedFile` becomes empty while a shown card is not already closing.
- Added `closingSelection` and `displaySelection` to `TimerOptions.qml`. The time label and default action-icon color use the active selection or its outgoing snapshot.
- Clear the snapshot when the close transition finishes. A new selected file clears any previous snapshot; a shutdown path with `popupHasBeenShown == false` does not capture a stale snapshot.
- No change to selection queuing, popup animation, frozen row anchor, Timer backend, profile schema, or settings.

## Validation

- `tests/timer/test_timer_options_selection_state.sh`: PASS.
- `tests/infrastructure/test_timer_options_selection_qml_suite.sh`: PASS for source/registration; eleven cases are registered. QML runtime SKIP because Quickshell/`qs` is unavailable in this environment.
- All `tests/timer/test_timer_options_*.sh`: PASS.
- KDE manual acceptance includes a new check for a custom-colored timer during same-row close.

## Scope boundary

This release addresses only the reported color flash. It does not change how the timer row itself is rendered, the configured exit animation, or how a click outside the card behaves.

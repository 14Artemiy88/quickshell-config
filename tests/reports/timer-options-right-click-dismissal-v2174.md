# Timer Options right-click dismissal correction — v2174

## User clarification

The v2173 behavior was too aggressive: right-clicking the timer whose options were open changed its color **and closed the options card**. The intended behavior is that right-click is only a color action and never dismisses Timer Options, regardless of whether the clicked timer is the selected one or another timer.

## Implementation

- Removed `TimerOptionsSelection.shouldCloseOptionsForRightClick()`; right-click no longer has a selection-based close predicate.
- `TimerWidget.updateTimerColorFromRightClick(file)` still invokes the existing `scripts/timer update_color` action with the configured mode and range, then returns handled without clearing `selectedFile`, capturing a close anchor, or triggering the exit transition.
- Direct row clicks and clicks routed through the full-screen overlay continue to use the same handler.
- Left-click switching, middle-click target-aware deletion, outside dismissal, and the v2171 close animation snapshot remain unchanged.

## Validation

- Timer Options shell tests: PASS.
- QML source/registration guard: PASS; the suite retains 14 registered cases, including separate same-target and other-target right-click cases.
- Actual QML runtime: SKIP because Quickshell/`qs` is unavailable in this build environment.
- Test inventory and CI coverage: 739/739; audit inventory: PASS.
- No timer script/backend, settings schema, persistence data, dependency, or README changes.

Manual KDE cases are in `tests/timer/TIMER_OPTIONS_SELECTION_MANUAL_TESTS.md`.

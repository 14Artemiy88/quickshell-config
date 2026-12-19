# Screen topology and LayerShell recovery — KDE Plasma manual tests

## Before testing

- Start Quickshell with the normal Plasma configuration and keep its log visible (`qs log` or the existing user service journal).
- Confirm configuration loading completes without `Type ScreenTopology unavailable`, `Cannot assign to non-existent default property`, or any subsequent singleton/type-load error. Do not begin suspend/resume checks if startup reports a QML load failure.
- Trigger or wait for a notification toast and confirm the log contains no `Binding loop detected for property "visible"` warning for `components/notifications/Notifications.qml`; the notification surface must still appear on the configured output.
- Test with the normal monitor layout first, then with an external display or dock if available.
- Keep at least one module surface visible (Bottom widgets, Settings, Launcher, Notifications, or OSD) so the remap can be observed.

## Suspend/resume

1. Open Settings and leave it on a page that uses the shared `WidgetWindow` surface. Suspend the machine and resume it. Confirm Settings returns to the same monitor and remains interactive.
2. Open Launcher, then suspend/resume. Confirm the Launcher reappears in its configured position, keyboard focus works, and no stale-screen warning appears.
3. Show Dashboard and at least one notification toast before suspending. After resume, confirm both surfaces render on the configured monitor and the notification queue is retained.
4. Trigger Volume, Player, and DND OSD surfaces after resume. Confirm they appear on a current output and their existing timeout/animation behavior is unchanged.
5. Keep Timer Options or the Timer-finished popup active during a suspend/resume cycle. Confirm the overlay returns on a live screen and remains dismissible.

## Output remove/add and DPMS

6. With two monitors connected, power-cycle or disconnect/reconnect the secondary monitor. Confirm Bottom modules migrate to a current output, each monitor has only one shared Bottom surface, and no window remains attached to the removed output.
7. Turn the active display off/on using the compositor or display controls. Confirm the shell remaps once after the output list settles rather than visibly cycling repeatedly.
8. If using a dock, suspend with the dock attached, disconnect it while suspended, then resume. Confirm surfaces bind to the internal panel; reconnect the dock and confirm monitor-specific placement returns.
9. Repeat a quick sequence of output changes. Confirm the debounce collapses each burst and does not create a continuous hide/show loop. Reconnect an output without changing its connector name or resolution and confirm a recreated screen object still causes a fresh bind.

## Layout editor and geometry

10. Open Dashboard or Launcher layout editing, then change the monitor topology or suspend while dragging. Confirm the transient drag is cancelled, no stale preview remains, and no coordinates are committed against a removed screen.
11. Open the Settings geometry editor, change outputs, and confirm the editor reacquires the configured/current monitor rather than keeping the old `ShellScreen` object.
12. Confirm monitor names and saved module geometry remain unchanged by recovery; no profile, settings, or layout data is rewritten merely because the display topology changed.

## Expected log/result

- No `LayerShell screen does not correspond to a real screen` warning attributable to a removed cached screen after the topology settles.
- No stale `ShellScreen` reference, invalid-screen binding, QML TypeError, or repeated recovery loop.
- No `Binding loop detected for property "visible"` warning from the Notifications `PanelWindow` during startup, topology recovery, or notification display.
- The surface may briefly unmap while outputs are changing; it must remap only after `Quickshell.screens` contains usable current screens. Transitional geometry is retried for at most ten seconds; normal operation has no polling.
- A runtime that never emits `Qt.ApplicationSuspended` must still recover through `Quickshell.screensChanged`.

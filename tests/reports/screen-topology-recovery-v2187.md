# Screen topology and LayerShell recovery — v2187

## Scope

Fix stale `ShellScreen` references and layer-shell surfaces that remain tied to a previous output after suspend/resume or a compositor output remove/add cycle. Rebinding is deferred until Quickshell exposes a non-empty, usable current screen set.

## Changes

- Added `services/ScreenTopology.qml` as the shared screen lifecycle controller and registered it as the root `ScreenTopology` singleton.
- Corrected the singleton root from `QtObject` to `Item`. The service owns `Connections` and `Timer` child objects; `QtObject` has no default property for those children and caused configuration loading to fail at `Connections` line 68. `Item` supplies the default `data` property required to parent these non-visual child objects. The singleton remains non-presentational and exposes the same API.
- Added a source regression guard requiring the `Item` root and rejecting a `QtObject` root, so this configuration-load failure cannot silently return.
- Corrected the Notifications `PanelWindow` bindings after a target-machine `Binding loop detected for property "visible"` warning. The selected notification output is exposed as the root-owned `notificationPopupScreen` binding; both `PanelWindow.screen` and its visibility gate consume that binding, and visibility no longer reads `popupWindow.screen` from the same window. This removes the self-referential effective-screen/visibility dependency while retaining the topology readiness gate and null-target protection.
- Added `js/utils/ScreenTopology.js` with testable current-screen identity, geometry-readiness, preferred/fallback resolution, first-screen, and stable storage-name helpers.
- The controller observes `Quickshell.screensChanged` and `Qt.application.stateChanged`. On suspend or output topology changes it marks LayerShell surfaces unavailable, debounces the transition for 450 ms, and only re-enables surfaces once every current screen has positive geometry. It retries incomplete geometry every 250 ms for up to ten seconds during the transition and suppresses repeated notifications for four seconds only when both geometry and exact screen-object identities are unchanged; replacement ShellScreen objects always trigger recovery; it does not poll during normal operation or while the screen list is empty.
- LayerShell roots are hidden while the topology is unsettled, then remapped on the fresh screen objects. Visibility also verifies that the assigned screen is still an exact member of `Quickshell.screens`; a non-null but removed object cannot make a surface visible. The shared per-monitor Bottom `Variants` surfaces use the same identity check.
- WidgetWindow, Dashboard, Launcher, Notifications, System OSD, Power Window, both layout editors, and proxy surfaces now use the shared readiness/current-screen contract.
- Layout editors, Dashboard, Launcher, Notifications, WidgetWindow, and BottomWidget cancel transient layout drags when surfaces unmap. Dashboard/Launcher invalidate their measured surface geometry after settling; layout editors clear removed `editScreen`/proxy references and reacquire the saved connector (or a current fallback). The timer-finished popup no longer stores a `ShellScreen`; it resolves `focusedOutputName` against the current screen list whenever needed.
- Removed stale-screen fallbacks from Dashboard and Notifications global-point targeting.
- Added four production-helper QML cases covering empty/transitional output sets, object-identity rejection of stale references, exact object-list equality for cooldown safety, preferred/fallback screen resolution, and stable screen storage identity. Added source/integration guards and a KDE suspend/resume, DPMS, dock, and layout-editor manual matrix.

## Validation

- `tests/infrastructure/test_screen_topology_recovery_qml_suite.sh`: PASS; structural singleton-root guard confirms `Item` is used for child `Connections`/`Timer` objects. QML runtime execution SKIP because neither `quickshell` nor `qs` is installed in the build environment.
- `tests/notifications/test_notifications_geometry_smart_edit.sh`: PASS; verifies the notification output is root-owned and that the PanelWindow visibility binding never reads `popupWindow.screen`.
- `tests/notifications/test_notifications_panel_mapping.sh`: PASS; confirms the notification PanelWindow remains mapped whenever the topology and target screen are ready, while idle content remains separately hidden.
- `tests/notifications/test_notifications_timer_integrated_recovery.sh`: PASS; integrated Timer/Notifications recovery and replacement stress completed.
- `tests/infrastructure/test_qml_delimiter_balance.sh`: PASS after the notification binding correction.
- Test inventory and `CHECK.sh` registration: 743/743, every test registered exactly once: PASS.
- CI test coverage: 743/743: PASS.
- Test audit inventory: PASS.
- `bash -n CHECK.sh` and the new test runner: PASS.
- Live suspend/resume and DPMS behavior cannot be claimed from this build environment; the target-KDE procedure is `tests/shared-ui/SCREEN_TOPOLOGY_RECOVERY_MANUAL_TESTS.md`.

## Compatibility and non-goals

- No new runtime dependency, persisted setting, profile field, geometry schema, or backend command was introduced.
- Screen recovery does not modify saved monitor names or layout coordinates.
- Existing per-module monitor selection, z-order, focus, animation, input-mask, notification queue, and module state remain owned by their existing components.
- The archive excludes `docs/` and contains only the `v2187/` root.

## Next

v2188 returns to the deferred Power Window settings-page move from General to Modules, preserving its existing page identity, navigation order, dirty/save/reset scopes, and profile ownership.

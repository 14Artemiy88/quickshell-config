# Per-monitor wallpaper connector lifecycle audit — v2167

## Scope

Audit the accepted v2166 implementation for stable connector targeting across
screen enumeration changes, output disconnect/reconnect, catalogue resolution,
physical target indication, per-output preference state, apply failure handling,
and Plasma-native persistence ownership.

This is an audit and regression-coverage release. No production QML, JavaScript
runtime, shell backend, worker, settings schema, wallpaper-data schema, or
runtime process topology was changed.

## Audited implementation

- Launcher selection is stored as the exact connector string in
  `wallpaperSelectedScreenName`; the live `Quickshell.screens` list is consulted
  whenever the current screen index is needed. A changed screen order therefore
  changes only the transient index, not the selected output identity.
- `Quickshell.screensChanged` forces a fresh catalogue generation while the
  wallpaper picker is active. The effective directory helper uses the selected
  connector only when it is uniquely present. A disconnected selection uses the
  global directory while the per-connector override remains stored.
- The ShellRoot target-frame `Variants` model follows the current live screen
  list. Each surface checks its own Screen object against the retained exact
  selected connector. A removed output has no surface; a reconnected output is
  eligible again only when its connector name matches uniquely.
- Manual apply checks that the selected connector is currently resolvable and
  passes the connector string to `scripts/set_wallpaper`. Plasma resolves it
  again with `screenForConnector(outputConnector)` at apply time. If the output
  disappears between selection and D-Bus execution, the backend returns an
  error and does not use the transient Quickshell index or the all-screen helper.
- Plasma startup restore remains intentionally disabled because Plasma owns
  and persists wallpaper state per output. Non-Plasma backends retain the
  existing applied-wallpaper restore behavior. Successful applies remain
  stored against the connector identity.

## Regression additions

- The wallpaper QML suite now contains eight cases. The new connector lifecycle
  case simulates output enumeration reorder, disconnect and reconnect; checks
  the frame resolver, selected-output catalogue path, global fallback while
  disconnected, retention/reactivation of the connector override, and applied
  state serialization under the same connector key. It also guards the live
  `screensChanged` reload and that topology changes do not replace the selected
  connector with an index.
- The Plasma backend shell test now simulates the selected connector
  disappearing after selection but before Plasma accepts the request. It
  requires a non-zero result and verifies there is no all-screen fallback.
- The screen identity source test and QML suite registration guard were
  extended to include the lifecycle scenario.
- The KDE acceptance checklist records user-confirmed v2165/v2166 behavior
  separately from still-unreported physical apply, hotplug/reconnect,
  persistence and click-through checks.

## Validation

- `test_launcher_wallpaper_scripts.sh`: PASS, including missing-connector
  apply-race rejection, connector-based Plasma targeting, swww output targeting,
  path quoting and independent catalogue directories.
- `test_launcher_wallpaper_restore.sh`: PASS.
- `test_launcher_wallpaper_screen_identity.sh`: PASS.
- `test_launcher_wallpaper_directory_overrides_settings.sh`: PASS.
- `test_launcher_accessible_mode_and_wallpaper_controls.sh`: PASS.
- `test_launcher_integration.sh`: PASS.
- `test_launcher_wallpaper_preferences_qml_suite.sh`: source and registration
  checks PASS; actual QML execution SKIP because neither `quickshell` nor `qs`
  is available in this build environment. The suite is registered with eight
  cases; the new case is a simulated helper/source regression, not a physical
  hotplug test.
- Test inventory consistency and CI coverage: PASS, 739/739 shell tests
  registered exactly once.
- Test audit inventory: PASS.
- `bash -n CHECK.sh`: PASS.
- Full CHECK was not run; it remains scheduled for v2200.

## Runtime acceptance status

The user explicitly accepted v2166 (`всё ок`), following the earlier
confirmation that Settings search highlighting works and the accent frame
appears and follows the selected monitor. This records acceptance of the v2166
fixes; no separate captured Quickshell log was supplied.

The following still require the actual two-monitor KDE Plasma session and are
not claimed as PASS by this audit:

1. Apply different images to both physical outputs and verify strict isolation.
2. Disconnect and reconnect one output; verify the same connector regains its
   catalogue directory and target frame.
3. Reorder the displays in KDE and confirm the physical connector mapping.
4. Restart Quickshell and verify Plasma's saved per-output wallpapers remain
   intact and are not overwritten by Launcher initialization.
5. Confirm click-through and focus behavior under the actual compositor.

The updated manual procedure is
`tests/launcher/LAUNCHER_WALLPAPER_DIRECTORY_ACCEPTANCE.md`.

## Result

The source audit found no production defect requiring a code change. v2167
strengthens simulated connector-lifecycle and apply-race regression coverage,
and records the actual boundary between user-confirmed v2166 behavior and the
remaining target-machine acceptance. The last explicitly accepted stable base
is v2166; v2167 is an audit candidate.

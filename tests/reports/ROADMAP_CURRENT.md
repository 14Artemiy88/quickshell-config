# quickshell-widgets — current roadmap

Updated: 2026-12-16
Last developed candidate: v2187 (LayerShell screen topology recovery after suspend/resume)
Last explicitly accepted stable base: v2186
Next release: v2188

## Current approved workstream — focused user requests

| Release | Scope | Status |
|---|---|---|
| v2171 | Preserve Timer selection/color through the options-card exit animation | Complete (candidate; target KDE check pending) |
| v2172 | Make middle-click deletion target-aware while Timer Options are open | Complete (candidate) |
| v2173 | Initial target-aware right-click color action | Superseded by v2174 clarification |
| v2174 | Keep Timer Options open after right-click on any timer; retain color change | Complete (candidate) |
| v2175 | Configurable independent left/middle/right Timer actions, including explicit Nothing option and 1/5/10-minute adjustment step | Complete (candidate; manual KDE check pending) |
| v2176 | Make Open-Meteo attribution visually unobtrusive while preserving provider-required credit and license link | Complete (candidate) |
| **v2177** | Align Weather Now attribution with the top-right placement already used by Hourly and Daily forecasts | Complete |
| v2178 | Inventory diagnostic tools, remove only proven obsolete entries, retain distinct troubleshooting and CHECK tools, add a maintained catalog | Complete (no safe deletions found) |
| v2179 | Add per-player-priority artwork visibility controls; disabled means no artwork and use the existing no-cover fallback | Complete (user accepted; stable base) |
| v2180 | Extract the Settings search/help hint popup into a shared styled primitive | Complete (user accepted) |
| v2181 | Remove the decorative vertical accent stripe from the shared Settings tooltip while preserving its common surface and behavior | Complete (candidate; KDE visual retest pending) |
| **v2182** | After a successful notification default action, raise the existing matching KDE application window without launching it again | Complete (candidate; live KDE acceptance pending) |
| **v2183** | Clear Launcher search only after the exit transition finishes; add an accessible delete control for persisted Run history entries | Complete (candidate; KDE visual acceptance pending) |
| v2184 | Give the Run-history delete control destructive red hover feedback and preserve selection on the next row (or previous row when deleting the last) | Superseded by v2186 for the persistent selection defect |
| **v2185** | Prevent Run-history deletion from briefly selecting/scrolling to the first row during model replacement | Superseded: user confirmed the first-row transition remained |
| **v2186** | Keep Run-history deletion within one persistent ListModel; remove one row in place and preserve selection across late history-load completion | Complete (user accepted; stable base) |
| **v2187** | Diagnose and fix stale LayerShell screen bindings after suspend/resume; rebind only after current Quickshell screens are available | Complete (candidate; target KDE suspend/resume verification pending) |
| **v2188** | Move the Power Window settings page from General to Modules, preserving user navigation order and existing reset/profile scopes | Next |


### v2187 result — LayerShell screen topology recovery

- Added the shared `ScreenTopology` singleton and pure `ScreenTopology.js` helper. It observes `Quickshell.screensChanged` plus `Qt.application` suspend/resume state, with a 450 ms settle debounce, bounded 250 ms retries for up to ten seconds only while output geometry is incomplete, and a four-second duplicate-event cooldown that ignores only identical screen objects with unchanged geometry; replacement screen objects always trigger recovery.
- Post-delivery correction after a target-machine startup error: `ScreenTopology.qml` now uses an `Item` root rather than `QtObject`, because the singleton owns child `Connections` and `Timer` objects and `QtObject` has no default property. Added a source guard that prevents this root-type regression. The exported singleton properties/functions and screen-recovery behavior are unchanged.
- Corrected a target-machine `Binding loop detected for property "visible"` warning on the Notifications `PanelWindow`. The output target is now a root-owned `notificationPopupScreen` binding shared by `PanelWindow.screen` and its visibility gate; visibility no longer reads `popupWindow.screen`, avoiding a self-reference through the layer surface effective-screen resolution. The readiness gate and null-screen protection remain intact. Added source guards to prevent this loop from returning.
- All relevant LayerShell PanelWindows are withheld while the topology is unsettled and remapped after every current screen has positive geometry; visible bindings also verify exact membership in the current screen list. Per-monitor Bottom Variants are gated by the same readiness state.
- WidgetWindow, Dashboard, Launcher, Notifications, System OSD, Power Window, both layout editors, and proxy surfaces now use the current-screen readiness/identity contract. Layout editors, Dashboard, Launcher, Notifications, WidgetWindow, and BottomWidget cancel transient drags when surfaces unmap. Layout editors discard stale screen references and reacquire the prior connector or a live fallback; Dashboard and Launcher remeasure their geometry after settling.
- The timer-finished popup now derives its target from the stored connector name on every evaluation instead of retaining a `ShellScreen` object. Dashboard, Launcher, WidgetWindow, and BottomWidget point targeting no longer falls back to a potentially removed window screen.
- Added four QML helper cases for empty/transitional outputs, identity-based stale-reference rejection, preferred/fallback selection, and stable storage identity. Added CHECK/CI source guards and a KDE manual matrix for suspend/resume, DPMS, dock changes, and layout editing.
- Screen-topology suite (including the singleton default-property regression guard), Notifications smart-edit and PanelWindow mapping guards, integrated Timer/Notifications recovery stress, QML delimiter balance, test inventory/CI coverage (743/743), audit inventory, and CHECK/runner syntax: PASS. Quickshell/`qs` is unavailable in the build environment, so QML runtime and live KDE suspend/resume behavior remain unverified.
- The first v2187 package failed during QML configuration loading because `ScreenTopology.qml` used `QtObject` with direct child `Connections`/`Timer`. This package is the corrected v2187 candidate; that root-type defect is fixed, but target-machine startup still needs confirmation.
- No dependency, setting/profile field, persistence schema, saved geometry, or README changed. Power Window settings relocation was moved to v2188 to honor the immediately preceding user-facing commitment that v2187 would address LayerShell recovery.

The implementation report is `tests/reports/screen-topology-recovery-v2187.md`; target-KDE steps are in `tests/shared-ui/SCREEN_TOPOLOGY_RECOVERY_MANUAL_TESTS.md`.

### v2186 result — persistent Run ListModel and in-place deletion

- Root cause confirmed after the user's report: v2184/v2185 rebuilt the visible Run results by replacing a JS-array model. `ListView` reset its current item when that model changed; assigning a neighbor index before/after the replacement could not prevent the first-row intermediate state.
- Replaced `property var runResults` with one persistent `ListModel` (`runResultsModel`) bound to `runList`. Delegates now consume explicit ListModel roles (`command`, `source`); `score` and `order` remain model roles for deterministic sorting.
- Deletion copies and selects the surviving next row (or previous row when deleting the last) before calling `runResultsModel.remove(index)`. After any optional shell-completion reinsertion, it resolves `currentIndex` again by the surviving command/source identity. It does not rebuild the visible Run model, replace the model object, or issue `positionViewAtIndex()`.
- If the deleted history command is also a valid shell completion for the current query, only that shell suggestion is inserted at its sorted position; unrelated visible rows and delegates remain in place.
- If the first asynchronous history read completes after a deletion, the mutation journal still wins. The visible list is reconciled by command/source identity with incremental `move`/`insert`/`remove` calls and the selected command is restored by identity, avoiding a model reset.
- Updated source guards, QML helper coverage, permanent KDE manual procedure, and this coverage row. Existing Settings, profiles, schemas, history file format, serialized writer, dependencies and unrelated Launcher behavior are unchanged.
- Focused Run history load/serial-write, Launcher integration, close/search, keyboard/focus, and QML delimiter tests: PASS. All Launcher test files were enumerated; one animation source guard is known to fail identically on the untouched v2185 baseline, and the full Launcher test loop timed out at the asynchronous search-race test. No full-suite pass is claimed.
- Inventory/CI coverage remain 742/742; actual Quickshell QML runtime is unavailable, so live target-Plasma acceptance remains mandatory. v2185 was not accepted by the user; v2186 was subsequently confirmed by the user and is the accepted stable base.

The implementation report is `tests/reports/launcher-run-history-stable-model-v2186.md`; manual acceptance is `tests/launcher/LAUNCHER_RUN_HISTORY_MANUAL_TESTS.md`.

### v2185 result — superseded after user verification

- v2185 preselected a neighbor before replacing the JS-array model and removed the post-delete scroll request. The user reported that the original first-row transition still occurred.
- The static tests had not exercised Qt Quick's model-reset behavior. v2186 replaces the array-backed ListView model with a persistent ListModel and row-level mutations instead of adding another currentIndex workaround.

### v2184 result — Run history delete feedback and selection continuity

- The delete cross for saved Run commands now uses the established destructive hover red `#ff6666`, matching Settings destructive/reset controls. The normal muted glyph and accessible control remain unchanged.
- After deletion, the next visible row takes the removed row's former index and becomes selected; deleting the last visible row selects the previous row, while deleting the only row leaves no selection. The replacement row is kept in view.
- `rebuildRunHistoryModel(preferredRunIndexAfterRemoval)` forwards the preferred position into `rebuildRunModel(preferredIndexAfterRemoval)`. This performs one rebuild with the intended current index, avoiding the previous reset-to-first-row behavior.
- Added `LauncherSelection.indexAfterRemoval()` with QML cases for first/middle/last/only-row and invalid-index bounds. Extended source guards and the KDE Run-history manual checklist.
- Focused Launcher tests, QML delimiter checks, test inventory (742/742), CI coverage (742/742), audit inventory, and CHECK syntax: PASS. QML runtime remains SKIP because Quickshell/`qs` is unavailable.
- No Settings/profile schema, history format, serialized writer, dependency, backend, README, or unrelated Launcher behavior changed.

The implementation report is `tests/reports/launcher-run-history-delete-selection-v2184.md`; manual acceptance is in `tests/launcher/LAUNCHER_RUN_HISTORY_MANUAL_TESTS.md`.

### v2183 result — Launcher close and Run history controls

- `hideLauncher()` no longer clears `searchField.text` while the exit transition is visible. It marks a pending reset, and `closeWindowTimer` performs the clear only after `keepWindowDuringClose` is released. If Launcher reopens before that point, the pending reset is cancelled.
- Added an accessible delete icon to Run rows whose model source is `history`. It invokes the existing `deleteRunHistory()` mutation/persistence path; transient shell suggestions stay non-deletable. Row click-to-fill, Delete and Ctrl+Delete remain unchanged.
- Updated the existing Launcher source guards and cross-layer coverage matrix; added a manual KDE checklist.
- Focused Launcher activation, async close/search races, Run history load race and serialized-write tests: PASS. QML runtime execution remains SKIP when Quickshell/`qs` is unavailable. Test inventory and CI wiring remain unchanged.

The implementation report is `tests/reports/launcher-close-run-history-v2183.md`; manual acceptance is `tests/launcher/LAUNCHER_RUN_HISTORY_MANUAL_TESTS.md`.

### v2182 result — raise the messenger window after notification activation

- The notification's protocol `default` action remains first and continues to own the exact chat/room navigation. Only after a successful activation does `Notifications.qml` enqueue a best-effort KWin window-focus request; the `DesktopEntry` is never executed a second time.
- Added `NotificationActivation.windowActivationIdentifiers()`. It returns only safe exact identifiers from `notification.desktopEntry`, `DesktopEntry.id`, and `DesktopEntry.startupClass`. Display `appName`, filesystem paths, and unsafe strings are excluded; a non-existent `startupWmClass` property is not accessed.
- Added `scripts/activate-notification-window`, a KDE-only transient KWin scripting bridge. It uses `qdbus6` / `qdbus`, loads a short-lived script, matches existing normal windows against `desktopFileName`, `resourceClass`, and `resourceName`, prefers an already active or attention-demanding match, otherwise chooses the uppermost non-minimized match from `workspace.stackingOrder`, unminimizes it if needed, and assigns `workspace.activeWindow` through KWin's ordinary activation path. It unloads the script after running.
- A single QML `Process` serializes bounded focus requests. Non-KDE sessions, missing qdbus/KWin, unsafe/missing identity, and no matching window are harmless no-ops. The bridge does not bypass KWin focus-stealing prevention and does not issue a second app launch.
- Added a mock-qdbus shell test for KDE gating, exact IDs, safe script generation, transient load/run/unload and no-op cases. Added two QML cases; the notification sender suite now registers 16 cases. Updated the coverage row and live manual test matrix for Telegram/Element focus, minimized and virtual-desktop windows, and false-match safety.
- KWin 6 API evidence: `workspace.stackingOrder`, `workspace.activeWindow`, `Window.desktopFileName`, `resourceClass`, `resourceName`, `normalWindow`, `minimized`, and `demandsAttention` are documented by KDE. Quickshell DesktopEntry 0.3.1 documents `id` and `startupClass`. The `/Scripting` D-Bus loader is an internal KWin interface, so the live target-Plasma check remains mandatory.
- Focused notification tests and mock-KWin bridge test: PASS; QML source/registration guard passes with 16 cases, while actual QML execution is SKIP because Quickshell/`qs` is unavailable. Test inventory and CI coverage: 742/742; audit inventory and `bash -n CHECK.sh`: PASS.
- No new dependency, Config key, profile field, settings schema change, persistent KWin script, or second application launch was added.

The implementation report is `tests/reports/notification-window-focus-activation-v2182.md`; manual acceptance is in `tests/notifications/NOTIFICATION_SENDER_ACTIVATION_MANUAL_TESTS.md`.

### v2181 result — clean Settings tooltip surface

- Removed the decorative vertical accent stripe from `components/settings/primitives/SettingsToolTip.qml` and removed its now-unused accent color property.
- Kept the Settings background, border, rounded corners, symmetric content padding, font, bounded width, wrapping, popup delay, focus and pointer behavior unchanged. Existing tooltip text, anchors and callers were not modified.
- Updated the five-case QML suite and source guard to require the clean tooltip surface and explicitly reject reintroduction of the accent stripe/property. Updated the Settings manual checklist and coverage matrix accordingly.
- No Settings configuration, profile, schema, search, keyboard-navigation or non-Settings tooltip behavior changed.
- QML source/registration and targeted Settings tests: PASS; QML runtime is SKIP if Quickshell/`qs` is unavailable. Manual KDE visual confirmation is pending.

The implementation report is `tests/reports/settings-tooltip-clean-frame-v2181.md`.

### v2180 result — shared Settings tooltip primitive

- Added `components/settings/primitives/SettingsToolTip.qml` as a reusable Qt Quick Controls ToolTip with the Settings background, outline, accent marker, font, scaled padding, bounded width and word-wrapped plain text.
- Migrated Settings search-match hints, editable controls, tabs, SettingsGroup headings, navigation folders, SettingsButton action tips, search status, and section-level Launcher/DND/Player/Modules/Window hints.
- Caller-specific text, visibility conditions, target parent and 350ms/450ms/500ms delays are preserved. Tooltips are non-modal, do not take focus and do not consume Escape/pointer events. There are no remaining native attached `ToolTip.visible/text/delay` declarations inside `components/settings`. Non-Settings tooltips are untouched.
- Added the five-case `qml/settings/tooltip_primitive.qml` suite, its CHECK source/registration guard, and KDE manual acceptance steps. Updated the field-tooltip regression guard and the coverage matrix.
- Search UI/highlight/controller, redundant field-tooltip, search options animation, accessibility, navigation order, description marker, profile dirty-state and Save/Reset scope guards pass. The search-shortcut lifecycle test's missing QML-case expectation is reproduced unchanged on v2179.
- Modified QML delimiter checks, `bash -n CHECK.sh`, inventory and audit guards pass. Production QML duplicate report-only scan: 134 files, 6,493 declarations, 0 candidate groups. Test inventory and CI coverage: 741/741. The QML suite registers five cases but runtime execution is SKIP because Quickshell/`qs` is unavailable. Live KDE visual/focus acceptance remains in `tests/settings/SETTINGS_TOOLTIP_MANUAL_TESTS.md`.
- No Config key, profile field, persisted setting, schema bump, dependency, backend, README or non-Settings tooltip behavior changed.

The implementation report is `tests/reports/settings-tooltip-primitive-v2180.md`.

### v2179 result — per-backend Player artwork visibility

- Added a second per-backend checkbox to the existing Player priority rows. The existing checkbox still enables/disables the source; the new checkbox controls only artwork display. All six known backends default to visible.
- Stored `showCover` in each existing `playerPriority` entry. Profile snapshots already deep-clone this array; profile apply and Player Reset normalize old/sparse entries so missing `showCover` values default to `true`. No separate Config key or settings-schema bump was needed.
- Shared `PlayerImage.isCoverEnabled()` now gates artwork in the main Player module, Dashboard Media card, and Player OSD. When disabled, each surface uses its existing no-cover fallback. Cover visibility is independent of backend enabled state and order.
- Added a searchable checkbox label per player, CHECK registration for `test_player_per_backend_cover_visibility.sh`, a four-case QML suite, coverage-matrix entry and live KDE acceptance steps.
- Validation: all 46 Player shell tests PASS; per-backend cover source/registration guard PASS; helper smoke 7/7; Reset smoke 2/2; Player OSD media integration and fallback-style tests PASS. Dashboard media seek and playback-toggle tests PASS independently. QML runtime is SKIP because Quickshell/`qs` is unavailable.
- Test inventory and CI coverage are 740/740; audit inventory PASS. The Dashboard media long-title source-count mismatch (expected 7, found 8) and Settings subtab dirty-scope audit failure are reproduced on the untouched v2178 baseline; both are unrelated to this change.
- Live KDE rendering/fallback acceptance remains in `tests/player/PLAYER_COVER_VISIBILITY_MANUAL_TESTS.md`.

The implementation report is `tests/reports/player-cover-visibility-v2179.md`.

### v2178 result — diagnostic tools inventory and cleanup

- Audited every file in `scripts/diagnostics/`, including direct callers, test consumers, CHECK/CI coverage, README and Settings references, and the role of each tool in its diagnostic pipeline.
- No diagnostic executable or AWK implementation was safely classifiable as unused or redundant. No tools, tests, instrumentation hooks, dependencies or README references were removed.
- Confirmed the Top Apps combined profiler is not a replacement for CPU-only/RAM-only drill-down; the general System Monitor benchmark does not replace subsystem profiling; Network interface accounting differs from cache-cadence simulation; and QML tokenizer/walker/collector/scanner/attached-handler audit are distinct pipeline stages or independent coverage oracle.
- Added the version-neutral `scripts/diagnostics/TOOLS.md` catalog with each diagnostic's purpose, role and maintenance policy. Added the full audit evidence at `tests/reports/diagnostic-tools-inventory-v2178.md`.
- No production runtime, instrumentation hook, CHECK/CI test, test inventory, coverage matrix, dependency, README or persistence schema changed.
- Diagnostic script syntax and focused regression suites: PASS. Test inventory and CI coverage remain 739/739; test audit inventory and CHECK syntax: PASS. Full CHECK remains deferred to v2200.

The inventory report is `tests/reports/diagnostic-tools-inventory-v2178.md`; the maintained catalog is `scripts/diagnostics/TOOLS.md`.

### v2177 result — align Weather attribution placement

- Weather Now's Open-Meteo attribution marker now uses `y: 1`, matching the top-right placement of the Hourly/Daily `WeatherList` marker. The right inset remains 2px on all three surfaces.
- Marker size, opacity, pointer/focus target, tooltip timing, provider credit and license URL are unchanged.
- Added source assertions to prevent Weather Now from drifting back to the bottom-right corner and to keep the forecast placement contract explicit.
- No weather provider/data behavior, Settings, profiles, scripts/backend, dependency or persistence schema changed.
- Weather source/provider and attribution tests: PASS; all 47 Weather shell tests, source/registration guard and QML delimiter checks: PASS. QML runtime remains SKIP where Quickshell/`qs` is unavailable. Inventory and CI coverage remain 739/739; test audit and CHECK syntax: PASS.
- Visual confirmation on KDE remains a user-side check; no live render is claimed from the build environment.

The report is `tests/reports/weather-attribution-position-v2177.md`.

### v2175 result

- Added `timerMouseLeftAction`, `timerMouseMiddleAction`, `timerMouseRightAction` and `timerMouseAdjustStep` with defaults that preserve the established click behavior.
- Supported action IDs: `none`, `options`, `delete`, `toggle_pause`, `random_color`, `restart`, `increase_time`, `decrease_time`.
- The explicit **Ничего** action consumes a timer-row click but performs no command and does not dismiss the options card. Clicks outside timer rows continue using the existing outside-dismissal lifecycle.
- Direct Timer row input and fullscreen overlay-routed input share one `performTimerMouseAction()` dispatcher. Time adjustment uses the existing `up`/`down` commands and a separate 1/5/10-minute step; wheel and Shift+wheel remain unchanged.
- Settings defaults, Config, profile snapshots, schema normalization, apply, Timer Reset, legacy defaults and Timer main-subtab dirty/save scope include the new fields. The settings schema version remains unchanged because the additions are optional and defaulted.
- Timer mouse controls live in the existing Timers main subtab under **Действия мыши**. The Settings UI exposes separate ЛКМ/СКМ/ПКМ selectors and shows the adjustment-step selector only when needed.
- Automated shell/source checks pass; QML source/registration guard registers 18 cases. Actual QML runtime is skipped because Quickshell/`qs` is unavailable. Manual KDE steps are in `tests/timer/TIMER_MOUSE_ACTIONS_MANUAL_TESTS.md`.

### v2176 result — quieter Weather attribution

- Keep the Open-Meteo attribution link on each Weather surface that displays Open-Meteo data. The provider's own instructions require an attribution link next to any location where its data are shown; removing all per-surface links would conflict with that requirement. Gismeteo-only output does not show the Open-Meteo marker. (Open-Meteo data licence: CC BY 4.0.)
- The shared `WeatherAttributionLink` renders an 8px muted info glyph inside the existing 12px pointer/focus target. It is 38% opacity at rest and becomes fully visible on hover or keyboard focus.
- The tooltip is delayed 450ms, names Open-Meteo, records that the data were adapted for quickshell-widgets, states CC BY 4.0, and explains that clicking opens the provider licence. The marker exposes an accessibility description.
- The same shared component serves Weather Now, Hourly, Daily and Dashboard weather cards. No provider logic, data cache, Settings, profile, script/backend, dependencies or persistence schema changed.
- Manual KDE checks are in `tests/weather/WEATHER_OPEN_METEO_DISPLAY_MANUAL_TESTS.md`. QML runtime execution is SKIP if `quickshell`/`qs` are unavailable; source tests do not claim a live visual pass.

## Completed workstream — per-monitor wallpaper directories and target indication

| Release | Scope | Status |
|---|---|---|
| v2156 | Source audit and shortlist; confirm global wallpaper catalogue is the remaining per-output gap | Complete (audit-only) |
| v2157 | Define persistent map, exact connector identity, global fallback, Settings UX, catalogue generation/race contract and manual acceptance criteria | Complete (contract-only) |
| v2158 | Add `launcherWallpaperDirectoryOverrides` to Config/defaults, profile snapshot/apply/reset, legacy defaults and Settings dirty/save scope; keep catalogue behavior unchanged | Complete |
| v2159 | Add pure map normalization, exact connector lookup and effective directory/path expansion helpers | Complete |
| v2160 | Resolve catalogue directory by selected connector; reload on connector/override changes; reject stale responses by generation | Complete |
| v2161 | Add compact Settings editor for connected unique connectors and retained disconnected connector overrides | Complete |
| v2162 | Complete profile, reset, catalogue, race, favourites/history/random and compatibility regression coverage | Complete |
| v2163 | Cross-module audit; verify no extra processes/backend changes; prepare two-monitor KDE acceptance | Automated audit complete |
| v2164 | Stage closure, limitations, final test matrix and next roadmap | Complete (implementation-stage closure; runtime acceptance remains external) |
| v2165 | Restore SettingsGroup-rooted subtab search metadata; add the click-through physical wallpaper target frame | Complete (user confirmed search highlighting and frame behavior) |
| v2166 | Fix the user-reported Process.onExited warning and move the physical target frame closer to screen edges | Complete; explicitly accepted as stable by the user |
| v2167 | Audit connector targeting and restore behavior across output reorder/disconnect/reconnect; test apply-time connector disappearance | Complete; user accepted v2167 |
| **v2168** | Record user acceptance, finalize the per-monitor wallpaper evidence matrix, close the workstream and select the next project item | Complete (acceptance recorded; per-case runtime logs not supplied) |

The v2157 implementation contract is `tests/reports/per-monitor-wallpaper-directory-contract-v2157.md`.
The implementation-stage closure and evidence matrix are `tests/reports/per-monitor-wallpaper-stage-closure-v2164.md`.
The current target-machine procedure is `tests/launcher/LAUNCHER_WALLPAPER_DIRECTORY_ACCEPTANCE.md`.

### v2167 result

- No production QML, JavaScript runtime, worker, backend, persistence schema or process topology changed. The accepted v2166 behavior remains untouched.
- Extended `qml/launcher/wallpaper_preferences.qml` with an eighth case simulating output reorder, disconnect and reconnect. It checks that the selected connector remains a string identity, the target-frame predicate follows that identity, the active catalogue switches to global fallback while disconnected, the saved connector override remains intact and is reactivated only when that connector returns, and applied state round-trips under that connector key.
- Extended `test_launcher_wallpaper_screen_identity.sh` and `test_launcher_wallpaper_preferences_qml_suite.sh` to guard the lifecycle test and live topology handler.
- Extended `test_launcher_wallpaper_scripts.sh` with a mocked Plasma apply race: if `screenForConnector()` cannot resolve the selected output by the time the backend runs, application fails and does not fall back to a positional or all-screen change.
- Focused wallpaper script/backend, restore, connector identity, settings/profile/reset, accessibility and Launcher integration tests: PASS. QML source/registration guard: PASS; actual QML execution: SKIP because `quickshell` and `qs` are unavailable.
- Test inventory and CI coverage remain 739/739; test audit inventory and CHECK syntax: PASS.
- The user confirmed v2165 Settings search highlighting and that the physical accent frame appeared/followed the selected monitor. The user accepted v2166 after the `Process.onExited` warning fix and 4px frame inset adjustment. These are recorded as user feedback, not as an independently captured log trace.
- Actual physical apply isolation, hotplug/reconnect, display reordering, Plasma-native wallpaper persistence after Quickshell restart, and compositor click-through still require the target KDE two-monitor session. The new QML case is simulated coverage only, not live hotplug evidence.
- Full CHECK remains deferred to v2200.

The v2167 audit report is `tests/reports/per-monitor-wallpaper-reconnect-audit-v2167.md`.
The v2168 final acceptance record is `tests/reports/per-monitor-wallpaper-final-acceptance-v2168.md`.

### v2168 result

- The user explicitly accepted v2167 with “всё ок”. This closes the per-monitor wallpaper workstream at the user-acceptance level; the accepted production baseline is v2167.
- Prior specific feedback is preserved: the user confirmed Settings search/subtab highlighting and the physical target frame in v2165, then accepted the 4px inset and `Process.onExited` warning correction in v2166.
- The v2167 connector-lifecycle audit and its regression coverage were accepted as a whole. No per-case KDE log, connector-name transcript, or independent checklist marks were supplied; this record does not fabricate itemized evidence for physical apply isolation, hotplug, compositor click-through, or Plasma restart persistence.
- The final coverage matrix now distinguishes user-level target-machine acceptance from automated test evidence. The build environment still lacks Quickshell/`qs`, so actual QML-suite execution remains SKIP here; shell/source tests and the existing simulated lifecycle tests remain the reproducible automated evidence.
- No production source, backend, worker, process topology, settings schema, wallpaper-data schema, dependency, or README changed in v2168.
- Full CHECK remains deferred to v2200.


## v2170 result — audit previously discussed backlog items

- Dashboard Escape close is already implemented as a Dashboard-owned `Qt.WindowShortcut`, routed through `HotkeyManager`, with focused-child ownership and context guards. `test_dashboard_escape_window_shortcut.sh` passes source/registration checks; QML runtime remains SKIP because Quickshell is unavailable.
- Network totals already have an explanatory Settings description covering live speed vs accumulated totals, boot/session vs reboot persistence, first-run initialization, system interface counters vs application session counters (including Transmission), decimal units and the interface-accounting diagnostic. `test_settings_description_toggle.sh` and `test_settings_network_persistent_totals_setting.sh` pass.
- The standalone timer CLI was previously removed from approved scope and is not reintroduced.
- Notification sender activation remains implemented in v2155 and source/automated-audited in v2169; only target KDE Telegram/Element live acceptance remains open.
- Focused tests: notification sender activation PASS; Dashboard Escape source/registration PASS; Settings descriptions PASS; persistent network totals PASS. Quickshell QML suites are SKIP in this build environment. Test inventory/CI coverage remain 739/739; test audit inventory and `bash -n CHECK.sh`: PASS.
- No production source, test inventory, coverage matrix, settings schema, dependency or README changed.
- No remaining explicitly approved production-code item was found among these previously discussed candidates. Do not invent a new feature scope; obtain explicit approval before implementation. The actionable non-code follow-up remains live Telegram/Element acceptance.

The detailed audit is `tests/reports/project-backlog-audit-v2170.md`.

## Historical implementation scope — Timer mouse interactions

The v2171–v2175 Timer changes are recorded in the current approved workstream table above and in their individual release sections. The broad Settings/Profile and Accessibility audits remain deferred; do not begin them without a new request.

### v2173 result — target-aware Timer right-click color action

- Preserve the established right-click action: invoke `scripts/timer update_color` for the timer under the pointer using the configured random-color mode and range.
- Add `TimerOptionsSelection.shouldCloseOptionsForRightClick()` backed by the shared exact-target predicate. Another timer's color can be changed without closing or changing the currently edited timer's options; right-clicking the selected timer applies the color action and then closes the options card through the existing anchor/animation lifecycle.
- Route right-clicks intercepted by the full-screen `TimerOptions` overlay to the row under the pointer, matching direct TimerWidget row behavior. A right-click outside all timer rows continues to dismiss the popup.
- Extend the Timer Options QML suite from 12 to 14 cases (different target and same target), strengthen source/ordering checks, and add manual scenarios for both direct and overlay-routed clicks.
- All 11 `tests/timer/test_timer_options_*.sh` tests: PASS. Timer Options QML source/registration guard: PASS; 14 cases registered, runtime SKIP because Quickshell/`qs` is unavailable. Test inventory and CI coverage: 739/739; test audit inventory: PASS.
- No settings, persistence schema, timer daemon/script behavior, README or dependencies changed. Full CHECK remains deferred to v2200.

The report is `tests/reports/timer-options-right-click-v2173.md`.

### v2172 result — target-aware Timer middle-click deletion

- Added `TimerOptionsSelection.shouldCloseOptionsForMiddleClick(selectedFile, clickedFile)` so the close decision depends on whether the middle-click target is the currently selected timer.
- Centralized deletion in `TimerWidget.removeTimerFromMiddleClick(file)`. Both the direct TimerWidget row handler and the fullscreen Timer Options overlay call the same function.
- When another timer is middle-clicked while options are open, that timer is deleted, pending selection for that timer is discarded, and the current options card remains open without an exit transition. When the selected timer is middle-clicked, it is deleted and `selectedFile` is cleared, invoking the existing animated close lifecycle.
- Left-click switching, right-click color changes, outside-click dismissal, selected-row anchor freezing and the v2171 outgoing color snapshot remain unchanged. A middle-click outside all timer rows retains the existing outside-dismissal behavior.
- Extended `qml/timer/options_selection.qml` to twelve cases, updated the source/registration guard, test coverage matrix and manual KDE cases. Timer selection state test: PASS; QML source/registration guard: PASS; actual QML runtime: SKIP because Quickshell/`qs` are unavailable.
- No timer script/backend, persistence, settings, dependency, or process changes.

The change is documented in `tests/reports/timer-options-middle-click-v2172.md`.

### v2171 result — Timer Options close-color regression

- Clicking the selected timer clears `selectedFile` immediately. Previously this also cleared `TimerOptions.selected`, causing the visible outgoing card to switch its timer label/action-icon color to `Config.text` (white in the user's theme) during its exit transition.
- Added a closing-only snapshot and a shared `displaySelection`; the snapshot is captured before the selection refresh and released after close completion. It is not retained for shutdown or across a new selection.
- Timer options selection QML suite now registers eleven cases. All Timer Options shell tests pass; QML runtime remains SKIP because Quickshell/`qs` is unavailable in this environment.
- Manual KDE acceptance was added to `tests/timer/TIMER_OPTIONS_SELECTION_MANUAL_TESTS.md`.
- No Timer backend, settings, persistence schema, or dependency changes.


## Completed work to preserve (do not repeat)

- Performance audit and optimizations, including CAVA, Top Apps, Network Stat, Networks and Volumes: complete. Reopen only for a new measured regression.
- Launcher Emoji and separate Unicode `>u` provider: complete.
- Centralized hotkeys/KGlobalAccel work: complete.
- OSD Volume/Player/DND and primary Notifications UI work: complete.
- Adaptive WidgetWindow/ModuleFrame presentation: primary implementation complete.
- Noctalia/Ryoku gap analysis and selected Unicode provider: complete.
- QML duplicate-member guard: tokenizer, scope walker, collector, fixtures, production scan, attached-handler correction, report-only CHECK integration and closure completed in v2145–v2154. Do not reopen without a demonstrated gap.
- Notification sender activation: implemented in v2155; v2182 adds a KDE-only best-effort window-focus bridge after the exact default action. The 16-case QML suite and mock-qdbus shell tests guard it; live Telegram/Element focus acceptance remains pending. Do not reimplement default-action navigation.
- Per-monitor wallpaper directories, Settings integration, catalogue resolver, connector-scoped state, Settings search routing and physical target frame are implemented. v2167 is the accepted stable base; v2168 closes the workstream documentation-only. Do not rework accepted behavior without a reproducible target-machine failure.

## Deferred / not approved for implementation

- Plugin runtime: deferred until a concrete need and separate trust-boundary/lifecycle/permissions design.
- Additional OSD types: require reliable backend events and an identified state owner.
- NetworkManager connection editor: rejected for current scope because KDE already provides native connection settings.
- Per-monitor wallpaper Light/Dark directories, automatic rotation/theme switching and per-monitor dynamic schemes: outside the completed v2156–v2164 scope; do not add speculatively.
- Richer QML inheritance/type/id analysis: defer until a concrete false negative/positive demonstrates need.

## Current acceptance follow-up — notification sender activation

| Release | Scope | Status |
|---|---|---|
| v2155 | Implement default-action-first activation and conservative DesktopEntry fallback | Complete (implementation) |
| v2169 | Verify the existing activation wiring, sender-resolution safety, focused regression coverage and prepare target KDE acceptance | Source/automated audit complete |
| **v2182** | Add best-effort KDE window raising after notification default-action activation, without duplicate app launch | Implementation/source tests complete; live Telegram/Element focus acceptance pending |

### v2169 result — notification sender-activation source/automated audit

- The v2155 implementation is already complete and wired into `Notifications.qml`; no duplicate implementation or production rewrite was needed.
- The click path extracts the protocol action whose identifier is exactly `default`, invokes it first, and only falls back to a DesktopEntry when there is no callable default action or invocation throws.
- Generic DesktopEntry lookup is lazy and conservative: explicit protocol ID first, then a unique observed sender identity, then one exact installed display-name match. Ambiguous or unknown senders do not launch arbitrary applications.
- Only generic DesktopEntry activation dismisses the tracked card locally; the successful protocol action owns its normal notification lifecycle. No shell command is constructed from sender strings.
- Twelve focused notification shell tests and the QML source/registration guard passed. The QML suite registers 14 cases. Inventory and CI coverage: 739/739; test audit inventory and `bash -n CHECK.sh`: PASS.
- Live QML/DBus execution was not possible because Quickshell/`qs` and the target KDE notification bus are unavailable in the build environment. Telegram/Element exact-chat activation and generic desktop-entry behavior remain pending target-machine checks; no per-app result or D-Bus trace is fabricated.
- No production code, test inventory, coverage-matrix entry, settings schema, dependency, or README changed. The existing coverage-matrix row was already accurate.

The detailed audit is `tests/reports/notification-sender-activation-audit-v2169.md`; the target-machine procedure and per-app results table are in `tests/notifications/NOTIFICATION_SENDER_ACTIVATION_MANUAL_TESTS.md`.

## Next implementation item — v2188

Move the Power Window settings page from General to Modules, analogous to Dashboard and Launcher. Preserve the existing page ID, user navigation order, dirty/save/reset scope, profile ownership and module enable/disable behavior. Do not rewrite the Power Window itself or create duplicate module settings.

LayerShell screen topology recovery is now implemented in v2187; its live suspend/resume, DPMS, and dock acceptance remains a target-KDE check. Notification Telegram/Element live acceptance remains a separate follow-up. Broad Settings/Profile and Accessibility audits remain deferred. Full CHECK remains reserved for v2200.

## Delivery and testing rules

- Archives: TAR.GZ only, exactly one root folder `vNNNN/`, no `docs/`.
- Do not add release history/version/build references to README files.
- Do not add Python/Node or other dependencies solely for tests.
- Candidate releases are not stable until the user explicitly accepts them.
- Full CHECK only at v2200; intermediate releases use focused tests, inventory/CI coverage, syntax, archive and SHA checks.
- QML source/delimiter checks are not a substitute for live Quickshell/Plasma runtime acceptance. Report runtime SKIPs honestly.
- Update this roadmap after every completed concrete item; the next task must start from the first unfinished row above.


### v2174 result — right-click keeps Timer Options open

- User clarified that right-clicking the timer whose options are open must change its color but must **not** close the options card. Right-clicking another timer likewise changes that timer's color without disturbing the currently open card.
- Removed `shouldCloseOptionsForRightClick()` and the same-target close branch. `updateTimerColorFromRightClick()` now only dispatches the established `update_color` command and returns; it does not clear `selectedFile`, capture an exit anchor, or start the close animation.
- Direct row and fullscreen overlay paths still share the same handler. Outside-click dismissal, left-click switching and middle-click target-aware deletion are unchanged.
- Timer Options suite remains at 14 cases; both right-click cases assert non-dismissal for other-target and same-target clicks, and confirm the existing `update_color` action is still dispatched. All Timer Options shell tests and source/registration checks PASS. Actual QML runtime remains SKIP because Quickshell/`qs` is unavailable. Test inventory and CI coverage remain 739/739; audit inventory PASS.
- No timer backend/script, settings, persistence schema, dependency or README changes.

The report is `tests/reports/timer-options-right-click-dismissal-v2174.md`.

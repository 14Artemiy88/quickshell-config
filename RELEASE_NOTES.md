# v2222

## Fix Networks blur tracking and visibility geometry

- Bind the Networks blur region to the moving `AnimatedVisibility` content and explicitly refresh the Quickshell `Region` when transition progress, panel geometry, content height, or scale changes.
- Remove the duplicate host-level height animation for Networks; its existing content-driven implicit-height animation remains the single source of panel resizing.
- Supply explicit logical slide distances from the Networks host dimensions so slide entry and exit use the panel's intended bounds rather than an outer surface/overscan size.
- Preserve the shared Bottom surface, click-through lifecycle, dynamic network list height, internal row morphing, and the default behavior of every other module.

## Validation

- Networks tests: 18/18 passed.
- Shared visibility/geometry, Bottom surface, Calendar layer order, and test-inventory checks passed.
- Test inventory: 758/758 test scripts are registered exactly once; `CHECK.sh` shell syntax passed.
- Two pre-existing animation tests still report their known source-section/marker mismatch on both v2221 and v2222.
- Runtime QML/blur and visual animation validation remain necessary in KDE Plasma because Quickshell is unavailable in the build environment.

## v2230

- Telegram notification clicks now request a best-effort Escape key after a successful protocol default action, so Telegram can leave its global search panel and return focus to the chat composer. This optional KDE Wayland workaround uses `wtype` or an already-running `ydotoold`; neither is a required dependency.

## v2236

- Fix Open-Meteo coordinate validation jq filter grouping for GitHub runner compatibility. The coordinate regex validates numeric syntax before `tonumber`, so the range and non-default checks no longer need `try/catch`.

## v2253

- Add a presentation-independent Gmail unread-count backend using the Gmail `users.labels.get` Inbox endpoint and the non-sensitive `gmail.labels` OAuth scope.
- Add a desktop OAuth 2.0 authorization flow with PKCE and a Google-compatible loopback IP callback, refresh-token storage, access-token caching, and explicit disconnect cleanup.
- Keep Gmail credentials in the machine-local secrets store, preserve other integrations' secrets, and scrub Gmail credentials from the secrets backup on disconnect.
- Persist stale/error state alongside the last good unread counter so a future Bar can distinguish cached data from a reconnect requirement.
- Add a JSON polling contract for unread threads/messages and tests for token handling, callback validation, cache reuse, stale-state persistence, and secret isolation.


## v2254

- Make Gmail OAuth loopback startup compatible with minimal `socat` builds by binding only to `127.0.0.1` without the redundant `range` option.
- Verify that the selected TCP port is actually accepting loopback connections before opening the browser, rather than treating a live `socat` process as proof that the listener is ready.
- Preserve and display the listener startup diagnostic when all port attempts fail, making bind/option failures actionable.
- Extend Gmail backend coverage for real loopback readiness and failed-listener diagnostics.


## v2255

- Preserve Google OAuth token-endpoint HTTP error responses during Desktop authorization and report the safe HTTP status, OAuth error code, and bounded error description instead of a generic exchange failure.
- Keep authorization codes, PKCE verifiers, and token payloads out of terminal diagnostics; separately distinguish curl transport failures.
- Request explicit consent together with offline access when connecting or reconnecting, ensuring Google can issue a refresh token after a prior authorization attempt.
- Extend Gmail backend coverage for HTTP 400 token exchange diagnostics, PKCE form parameters, consent/offline parameters, and credential redaction.


## v2256

- Add a hidden-prompt `scripts/gmail client-secret` setup command so the user's Google OAuth Desktop client secret can be stored locally without exposing it in shell history or process arguments.
- Include the OAuth client secret in both authorization-code exchange and refresh-token requests while retaining PKCE for the installed-app flow.
- Keep the client secret in the machine-local secrets store, outside portable settings and profiles; preserve it when the refresh token is stored and remove it on Gmail disconnect.
- Extend Gmail backend coverage for client-secret storage, curl-config transport without argv leakage, token exchange, refresh, missing-secret guidance, and disconnect cleanup.


## v2257

- Preserve Gmail REST API error reason, short sanitized message, and HTTP status in the persistent status JSON instead of collapsing every HTTP 403 into a generic permission-denied state.
- Distinguish a disabled Gmail API, insufficient OAuth scope, Workspace domain policy, and quota/rate-limit failures with actionable CLI guidance while retaining the last good unread count.
- Extend the Gmail backend test with a mocked `accessNotConfigured` response to verify the durable diagnostic contract and stale-count retention.


## v2258

- Add native file-manager drag-and-drop to the Mopidy content area with two explicit targets: “Добавить” and “Заменить плейлист”; accept CopyAction only so dropped source files are never moved.
- Resolve local file URLs through Mopidy's library API, recursively expand dropped directories, de-duplicate tracks, and skip unsupported or non-local sources.
- Make playlist replacement transactional with respect to insertion: add the resolved tracks first, then remove only queue entries captured before the drop; preserve the existing playlist when insertion fails and report partial queue-removal failures.
- Lock queue mutations during external drops, drain deferred refreshes after concurrent queue polling, and report added/skipped counts or actionable failures.
- Add backend integration coverage and a native QML DropArea contract suite.


## v2259

- Rework Mopidy external file/folder drop targets into vertically stacked, equal-height zones: “Добавить” above and “Заменить плейлист” below.
- Let both targets occupy the full available drop surface apart from the consistent decorative outer inset and the inter-zone gap.
- When the queue is empty, show only a full-height “Добавить” target and route drops from every vertical position to append mode; reset the highlight if the queue becomes empty during an active drag.
- Extend the Mopidy external-drop QML contract for vertical midpoint selection, empty-queue behavior, and full-area zone layout.


## v2260

- Add a lightweight per-monitor informational Bar with no reserved work area and a click-through transparent surface, keeping the existing top-left clock widget clear.
- Show running application icons grouped by desktop app ID and filtered to the monitor where their windows are visible; include active-window and multi-window markers.
- Add a keyboard-layout indicator through KDE Plasma's keyboard-layout D-Bus service, an available-updates count through PackageKit or Arch `checkupdates`, and a Gmail unread indicator backed by the existing OAuth integration.
- Keep each status source optional: unavailable keyboard D-Bus or package backends stay hidden, and an unconfigured Gmail account does not produce a false zero count.
- Poll keyboard layout, package updates, and Gmail at separate bounded intervals; retain the last known Gmail count and mark it when stale.
- Add a separate Bar enable/disable row to Settings → Modules with independent profile Save/Reset support; persist only `modules.bar` and exclude Bar from widget geometry, frame, background, blur, and monitor maps.
- Size the Bar capsule to its visible content and keep its left edge clear of the default top-left clock widget; show a warning state for configured Gmail accounts even before their first successful count.
- Add shell tests for KDE layout parsing, PackageKit/Arch update backends, Bar profile persistence, monitor-specific application grouping, and Gmail count visibility.


## v2261

- Move Bar's per-monitor `Variants` into the Bar component and make each generated `PanelWindow` the direct delegate root with its own required `modelData` screen property.
- Mount Bar once from `shell.qml`; it now creates and tears down its own monitor surfaces as the screen topology changes.
- Extend Bar integration tests to enforce direct screen-model injection and prevent the intermediate component handoff that left `modelData` undefined.


## v2262

- Bound the Bar's running-application strip to the capsule width remaining after keyboard, update, and Gmail indicators, the decorative margins, and the reserved top-left clock area.
- Keep the currently active application visible when other application groups overflow; show a compact overflow count instead of silently clipping icons.
- Preserve a useful active-app indicator even when only one application slot fits, and hide app icons rather than partially clipping them when no complete slot is available.
- Render an explicit unknown Gmail count while the first poll is pending, retain stale cached counts with a warning suffix, and never display a fabricated zero for an unknown count.
- Extend the Bar production-model QML suite for width reservations, active-app retention, overflow counts, and fresh, stale, disconnected, and unknown Gmail states.

## v2263

- Replace frequent keyboard-layout subprocess polling with a long-running KDE D-Bus signal monitor that refreshes the current layout immediately on `layoutChanged` and `layoutListChanged`.
- Retain a low-frequency 15-second fallback poll only while the D-Bus signal monitor is unavailable; recover the monitor with bounded backoff and reset retries only after a stable minute.
- Refresh Bar status after system resume, but re-query PackageKit/Arch updates and Gmail only when their snapshots have expired or their last state indicates an error; skip unavailable update backends and unconfigured Gmail accounts.
- Stop the keyboard signal monitor and pending recovery work when the Bar module is disabled.
- Extend Bar model coverage for KDE signal filtering and resume freshness decisions, and register the Bar/Gmail test groups in the test-directory index.


## v2264

- Group Wayland modal/dialog toplevels under their root application instead of creating duplicate app entries or inflating independent-window counts.
- Inherit the root application's app ID and screen assignment when a child dialog does not expose them, while preserving active state from the dialog.
- Count an unlisted parent only once when multiple child dialogs are present in a compositor model snapshot.
- Extend the Bar production-model QML suite with modal-parent grouping, screen/application inheritance, and cross-monitor dialog coverage.


## v2265

- Replace the empty KDE Plasma running-app source with the Plasma Workspace `org.kde.taskmanager` QML TasksModel, while retaining Quickshell `ToplevelManager` for non-Plasma compositors.
- Filter application groups per monitor through the native TaskManager model and preserve app identity, active state, and child-window counts in the shared Bar model.
- Add an installer helper that registers a hidden Quickshell desktop entry requesting KWin's restricted `org_kde_plasma_window_management` interface; refresh KDE service metadata and provide status/removal commands.
- Keep the KDE-only QML import lazy so other Wayland compositors do not require the Plasma TaskManager module.
- Extend Bar model tests for Plasma application groups and add coverage for KWin permission registration, idempotence, non-KDE no-op behavior, removal, and missing executables.


## v2266

- Change the Plasma running-app model from per-monitor visible windows to a desktop-wide application set shown consistently on every Bar surface.
- Keep minimized windows in the running-app list so minimizing an application no longer removes its icon.
- Preserve the complete Plasma `AppId` and launcher URL through the Bar model; treat `AppId` as a KService storage ID rather than a filename, so legitimate IDs such as `org.telegram.desktop` are not truncated.
- Replace fuzzy icon matching with ordered exact `DesktopEntries.byId()` lookups using the native app ID and launcher URL desktop-entry forms, falling back to a neutral generic icon instead of a potentially unrelated match.
- Extend the Bar QML production-model suite with regression cases for Telegram's ID suffix, exact desktop-entry candidates, and retained launcher identity.


## v2267

- Keep minimized Plasma Wayland windows in the running-application model by disabling both minimized and hidden-task filters; KWin's Wayland task model reports minimized windows through the `IsHidden` role as well.
- Use stable alphabetic application ordering instead of last-activated ordering so focusing or restoring an app does not move its icon to a new position.
- Preserve the readable Plasma application name in the shared Bar model and expose it as the icon accessible name, making unclear application icons identifiable to assistive tools.
- Extend Bar regression coverage for hidden/minimized task retention, stable app positions across focus changes, and preservation of application names.
- Explicitly guard the Bar as a passive, click-through indicator without click handlers or task activation/minimize actions.


## v2268

- Add a dedicated Settings → Modules → Bar subtab with independent profile Save/Reset for application visibility, minimized-window visibility, application grouping, window-count badges, active-app highlighting, keyboard layout, update availability, and Gmail unread status.
- Bind the Plasma TaskManager minimized and hidden filters inversely to the user-facing "show minimized windows" preference: both filters stay disabled by default, and are enabled only when the user opts to hide minimized windows.
- Switch the Bar from per-monitor `Variants` to one `PanelWindow` on the monitor selected by the existing global `Config.monitorName`, with the existing first-screen fallback.
- Avoid instantiating the KDE TaskManager backend when the running-app indicator is disabled, and stop Bar status providers when their corresponding indicators are turned off.
- Extend Bar/profile tests and update Modules page Save/Reset and settings-schema contracts for the new Bar subtab.


## v2269

- Promote Bar preferences from the Modules subtab to a dedicated top-level Bar settings page with its own shared page-host Save/Reset scope.
- Keep only the Bar enable/disable row in Modules; move indicator visibility and running-application behavior controls to the standalone Bar page.
- Preserve existing customized navigation order when upgrading v2268 profiles, inserting the newly registered Bar page immediately after Launcher instead of appending it after General.
- Update defensive profile/apply fallbacks, remembered-page IDs, page labels, and collapsible-navigation schema so Bar is retained even when an older or partial settings snapshot is normalized outside the primary registry.
- Respect later user customization: if Bar has been moved into another folder or extracted as a standalone row, migration does not recreate a duplicate empty Bar group.
- Extend navigation and profile coverage for the single-row Bar destination, the v2268-to-v2269 migration, and custom Bar membership preservation.


## v2270

- Hide the running-applications, keyboard-layout, and Gmail settings frames whenever their corresponding Bar indicator is disabled; the main indicator toggles remain available.
- Discover the complete keyboard layout catalog configured in KDE through `getLayoutsList`, including XKB variants, and expose per-layout Glyph and font rows through the shared icon-variant primitive.
- Store keyboard Glyph and font overrides by a stable layout-code/variant key so switching layouts selects the matching custom mark and typeface while unconfigured layouts retain their detected label and system font.
- Reuse the shared icon-style primitive for keyboard and Gmail Glyph sizing, color, offsets, and Gmail icon visibility; reuse the text-style primitive for Gmail unread-count font, size, color, and offsets.
- Keep all new Bar icon/text presentation values inside the Bar profile settings map and its independent Save/Reset scope; avoid leaking Gmail text-outline settings into global Config.
- Extend keyboard D-Bus parsing and Bar model/profile tests for multi-layout discovery, variant-specific Glyph resolution, sparse overrides, and safe style ranges.

## v2271

- Animate the conditional Bar settings frames for running applications, keyboard layout, and Gmail with the shared `MorphGeometry` primitive.
- Expand and collapse each frame from its measured content height, keeping the frame mounted and clipped until its exit animation completes.
- Reuse the shared appearance animation duration and enter/exit easing so Bar settings follow the same motion profile as the rest of QS.
- Extend the Bar settings/profile contract test to verify all three independent morph containers, content-driven target heights, visibility retention, and shared animation settings.

## v2272

- Pair the existing Bar settings frame height morphs with opacity interpolation driven by the same normalized progress, so frames and their contents fade in and out in sync instead of only expanding or collapsing.
- Extend the Bar settings/profile contract test to verify that each conditional frame uses the shared morph progress for opacity.

## v2278

- Make the Gmail indicator in the informational Bar open `https://mail.google.com/` in the desktop default browser on a left click.
- Keep the Bar click-through everywhere else by restricting its layer-shell input mask to the Gmail click target only.
- Extend the Bar QML contract test to verify the isolated input region, primary-button-only activation, pointer cursor, and exact external URL.


## v2279

- Keep the Gmail icon and unread count in a dedicated visual Row inside a sized wrapper, and place the left-click MouseArea as a sibling overlay rather than as a Row child.
- Prevent the full-size click target from participating in the Row's implicit geometry, which could displace or collapse the Gmail indicator while the Bar input mask was active.
- Extend the Bar QML contract test to verify the separate visual row and click-target wrapper sizing.

## v2280

- Animate the Bar running-application strip, keyboard layout, update count, and Gmail indicator as their visibility or availability changes; keep the previous app snapshot mounted until its exit transition completes.
- Fade and scale each Bar item while its slot width collapses or expands, so neighbouring items and the capsule follow the same normalized progress instead of jumping after a visibility toggle.
- Animate the optional Gmail Glyph, active-application marker, and window-count badges independently; preserve the Gmail-only input region and default-browser click action.
- Interpolate the app/status insets and divider geometry with item visibility progress to avoid a final capsule-width or spacing snap.
- Add a shared Bar visibility-slot primitive and focused source-contract coverage for transition lifecycle, retained app rows, layout interpolation, and click-through behavior.

## v2281

- Detect available Debian/Ubuntu package updates through the existing local APT package indexes when PackageKit reports no updates or is unavailable; the query does not refresh indexes or install packages. Recheck update availability every ten minutes while the indicator is enabled.
- Preserve PackageKit as the preferred source when it reports available updates, and keep Arch `checkupdates` as the additional fallback.
- Add profile-backed update-indicator Glyph, visibility, size, color, and X/Y offset settings through the shared `SettingsIconStyleEditor` primitive.
- Keep the existing upward-arrow Glyph, accent color, and display size as defaults; hiding the Glyph leaves the available-update count visible.
- Extend Bar provider tests for APT fallback and settings tests for the customizable update Glyph and its bounded values.


## v2282

- Keep the Bar capsule's left and right outer insets while any status indicator remains visible, so disabling the running-application strip does not let the frame touch or overlap the keyboard-layout indicator.
- Give the right-anchored status-indicator Row an explicit width equal to its implicit content width, keeping its left edge and the app/status divider aligned with the actual rendered indicators.
- Extract the animated capsule inset and width calculations into the shared Bar model and add coverage for apps-only, status-only, combined, and in-progress layouts.

## v2283

- Add profile-backed left-to-right ordering for all four Bar groups: running applications, keyboard layout, available updates, and Gmail, using the existing drag-reorder settings primitive.
- Reposition each group from one shared layout model, with animated inter-widget gaps and a divider that follows the application-list boundary when it is moved.
- Recalculate application overflow capacity from the complete ordered widget layout so moving indicators does not cause overlap or clipped app icons.
- Keep the established order for legacy profiles and omit the default order from sparse profile storage; custom ordering remains inside the Bar page Save/Reset scope.
- Extend Bar QML model and profile/geometry regression coverage for normalization, custom order, divider placement, animated gaps, and width reservation.

## v2284

- Promote Bar geometry into the shared Settings → Appearance → Modules overview with editable X/Y/Width/Height fields; preserve the right-aligned, content-sized capsule as the default when X and Width remain automatic.
- Add the standard module frame, background, and blur controls for Bar, with independent row-level Save/Reset and inclusion in the Modules page profile scope.
- Route Bar through the shared module geometry and monitor model, and support Smart Editing drag with the shared layout-editor proxy, monitor detection, and persistent local coordinates.
- Preserve the Gmail-only input region outside Smart Editing; expose the complete Bar capsule as the drag surface only while the shared layout editor is active.
- Extend Bar geometry, monitor, profile Save/Reset, and Smart Editing contract coverage.


## v2285

- Add a profile-backed horizontal/vertical Bar orientation selector; existing profiles remain horizontal by default.
- Reuse the saved widget order as the primary-axis sequence in vertical mode, stack running-application icons in a single column, and turn the app separator into a horizontal divider.
- Extend the shared Bar visibility slot so its animated primary dimension switches from width to height in vertical mode while preserving opacity, scale, retained content, and Gmail click handling.
- Calculate vertical panel length, cross-axis width, app overflow capacity, and Smart Editing geometry from the selected screen dimensions; expose vertical length and thickness semantics in the Modules geometry tooltips/fields.
- Extend Bar model and QML contract coverage for orientation defaults, profile persistence, vertical ordering, cross-axis sizing, app capacity, and both slot animation axes.


## v2286

- Expose the external file-drop targets' Add and Replace captions in Mopidy settings, with separate editable text values and the shared five-field text-style editor for font, size, color, and X/Y placement.
- Keep each drop-target caption at its configured text color while the drag target is active; the existing background and border continue to signal the selected Add/Replace action.
- Persist both captions and styles in Mopidy profile Save/Reset, normalize legacy/full and sparse profile values, and support the standard text-outline settings for each caption.
- Extend Mopidy settings/runtime contract coverage for both configurable drop captions and stable hover colors.

## v2323

- Fix stale font-family text reappearing after a settings Reset or profile refresh when the input regains focus.
- Make the shared font field use one explicit draft value for both user edits and externally restored settings; remove the focus-toggled `TextField.text` binding that could restore an older value.
- Extend font-field primitive, text-style synchronization, and QML regression contracts to cover external Reset updates and focus-cycle stability.


## v2324

- Bound the calendar's vertical entrance/exit travel to 64 logical pixels, matching the established Networks popup behavior instead of moving by the full calendar height.
- Preserve the selected animation style, profile, duration, blur tracking, and input-region lifecycle while keeping the calendar's slide distance compact.
- Add a focused regression contract for the calendar's bounded visibility geometry.

## v2325

- Replace Calendar's nested `AnimatedVisibility` wrapper with the shared `BottomWidget` host-level visibility transition; the previous nested transform could show the popup at stale, elevated geometry before it settled.
- Drive Calendar content position, input-region visibility, and background-blur geometry from the same host transition so all three remain synchronized from the first frame.
- Preserve the existing Calendar animation style, profile, style-specific duration, and bounded 64-logical-pixel vertical travel.
- Update Calendar visibility geometry, input-region, and duration regression contracts for the single host-level transition.


## v2326

- Move Calendar visibility back to the dedicated `WidgetWindow` pattern used by Networks; the shared full-screen Bottom Item host did not keep the popup's first-frame position and its local slide geometry in sync.
- Keep the Calendar window anchored to its configured monitor coordinates and animate only its local content with the same `AnimatedVisibility` path and bounded 64-logical-pixel travel as Networks.
- Route Calendar input masking, keyboard focus, and blur through its own dedicated window; remove the obsolete Calendar input/blur regions and focus ownership from the shared per-monitor Bottom surface.
- Preserve the Bottom layer outside layout editing and the Top layer during layout editing; update shared-surface counts, Calendar/Networks window contracts, QML integration guards, and KDE manual acceptance notes.

## v2327

- Fix clipped Calendar slide transitions by sizing the dedicated WidgetWindow surface for the complete translated travel distance, plus any measured easing-curve overshoot.
- Expose explicit horizontal/vertical travel distances on WidgetWindow and keep Calendar and Networks surface overscan synchronized with their AnimatedVisibility distances.
- Preserve the saved window anchor, independent Bottom-layer window, content position, input mask, blur tracking, selected animation profile, and bounded 64-logical-pixel travel.
- Extend Calendar and WidgetWindow geometry regression coverage to prevent the layer-shell surface from clipping the entrance or exit transition.

## v2328

- Shorten only Calendar's vertical entrance/exit travel from 64 to 32 logical pixels so the full animation remains visible without beginning too far from its configured position.
- Keep WidgetWindow overscan matched to the Calendar travel plus the selected easing overshoot; Networks and other windows retain their own distances.
- Update Calendar geometry contracts to guard the compact travel and prevent the previous full-height/64px path from returning.

## v2329

- Restore `WidgetWindow` slide overscan to the v2326 contract: only measured easing overshoot is added to the layer-shell surface; the full slide travel is not folded into the global window geometry.
- Keep Calendar on its dedicated `WidgetWindow` and make its transition lifecycle match the proven Networks pattern: disable duplicate height animation, use local `AnimatedVisibility`, and keep input, blur, and layout-edit visibility synchronized.
- Preserve Networks and Settings animation wiring from v2326; add regression contracts preventing the v2327 global overscan change from returning.


## v2330

- Fix the Calendar slide appearing mostly at once: its 64-logical-pixel local movement was larger than the layer-shell surface's curve-only overscan, so most of the translated calendar was clipped until the final part of the transition.
- Add an opt-in per-WidgetWindow vertical travel reservation, disabled by default; Calendar alone reserves its complete bounded travel plus the selected easing overshoot and shares the exact same distance with `AnimatedVisibility`.
- Keep the v2326 generic WidgetWindow geometry unchanged for Networks, Settings, and all other windows; add regression checks for the opt-in behavior and the unchanged default path.


## v2331

- Make explicit Calendar slide overscan directional: `slideUp` reserves space above the saved anchor, while `slideDown` reserves space below it.
- Keep curve overshoot padding separate and symmetric, preserving the v2326 geometry for WidgetWindows that do not opt into a fixed slide distance.
- Keep Calendar's layer-shell anchor, local AnimatedVisibility travel, content origin, input mask, and blur region aligned so the transparent surface does not jump to the opposite side during open/close.
- Extend Calendar and global geometry contracts for one-sided overscan, scaled coordinates, and unchanged Networks/Settings defaults.

## v2332

- Correct Calendar slide visibility travel: use the full animated content height instead of Networks' compact 64-logical-pixel cap, so the complete Calendar panel starts outside its fixed viewport and is revealed continuously.
- Restore `WidgetWindow.qml` exactly to the v2326 positioning and profile-only overscan implementation; remove all v2330/v2331 per-window directional reservation changes that could perturb the saved anchor or other windows.
- Keep Networks' own bounded `Math.min(64, height)` transition unchanged, and retain Calendar's independent window, local `AnimatedVisibility`, disabled duplicate height animation, blur region, and input-mask lifecycle.
- Extend Calendar visibility contracts to distinguish the short Networks selector from the full-height Calendar panel and guard the v2326 global window geometry.


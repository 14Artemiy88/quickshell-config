#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/bar/running_apps.qml"
MODEL="$ROOT/js/bar/BarModel.js"
BAR_OPTIONS="$ROOT/js/bar/BarSettings.js"
CUSTOM_OUTPUT="$ROOT/js/bar/CustomBarOutput.js"
BAR="$ROOT/components/Bar.qml"
STATUS="$ROOT/services/BarStatus.qml"
PLASMA_BACKEND="$ROOT/components/bar/PlasmaTasksBackend.qml"
PLASMA_ICON="$ROOT/components/bar/PlasmaTaskIcon.qml"
PLASMA_ACCESS="$ROOT/scripts/bar_plasma_access"
INSTALLER="$ROOT/install.sh"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$MODEL" && -s "$BAR_OPTIONS" && -s "$CUSTOM_OUTPUT" && -s "$BAR" && -s "$STATUS" && -s "$PLASMA_BACKEND" && -s "$PLASMA_ICON" && -x "$PLASMA_ACCESS" ]] || { echo 'Bar QML suite or production sources are missing' >&2; exit 1; }
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 74 ]] || { echo 'Bar running-apps QML suite must contain seventy-four cases' >&2; exit 1; }
grep -Fq 'Test.finish("bar-running-apps", 74)' "$SUITE" || { echo 'Bar running-apps QML suite result count is not finalized' >&2; exit 1; }
qsw_assert_contains "$MODEL" 'toplevel.appId' 'Bar derives running applications from Wayland toplevel app IDs'
qsw_assert_contains "$MODEL" 'toplevel.screens' 'Bar filters running application groups by monitor'
qsw_assert_contains "$MODEL" 'toplevel.parent' 'the non-Plasma fallback associates modal dialogs with their root application'
qsw_assert_contains "$CUSTOM_OUTPUT" 'function appendChunk(current, chunk, currentBytes, maxBytes)' 'custom widget output accumulation checks a UTF-8 byte budget before appending each chunk'
qsw_assert_contains "$MODEL" 'function runningApplicationsFromPlasmaGroups(groups, groupApplications)' 'Plasma TaskManager groups map to the shared Bar app model with configurable grouping'
qsw_assert_contains "$MODEL" 'function plasmaApplicationId(appId, launcherUrl, appName)' 'Plasma app identity has launcher-URL and name fallbacks'
qsw_assert_contains "$MODEL" 'function plasmaDesktopEntryCandidates(appId, launcherUrl)' 'Plasma icon lookup uses exact desktop-entry identities instead of fuzzy guesses'
qsw_assert_contains "$MODEL" 'function isDesktopEntryIconPath(icon)' 'absolute desktop-entry PNG/SVG paths bypass theme-name resolution'
qsw_assert_contains "$PLASMA_BACKEND" 'roleDecoration: Qt.DecorationRole' 'Plasma task icons use KDE TaskManager native QIcons'
qsw_assert_contains "$PLASMA_BACKEND" 'taskData(index, roleDecoration)' 'each root task reads its resolved QIcon'
qsw_assert_contains "$PLASMA_BACKEND" 'taskData(childIndex, roleDecoration)' 'grouped tasks can read their child window QIcon'
qsw_assert_contains "$PLASMA_ICON" 'import org.kde.kirigami.primitives as Kirigami' 'KDE-only icon renderer uses the Plasma 6 Kirigami module'
qsw_assert_contains "$PLASMA_ICON" 'Kirigami.Icon {' 'KDE-native QIcons are drawn through the Qt 6 Kirigami icon painter'
qsw_assert_contains "$PLASMA_ICON" 'roundToIconSize: false' 'the small task icon preserves the Bar icon dimensions'
qsw_assert_contains "$BAR" 'BarModel.isDesktopEntryIconPath(desktopIcon)' 'Bar passes absolute desktop-entry icon paths directly to Image.source'
qsw_assert_contains "$MODEL" 'names such as "org.telegram.desktop" legitimately end with that suffix' 'native app IDs preserve a legitimate .desktop suffix such as Telegram'
qsw_assert_contains "$BAR" 'readonly property bool plasmaSession' 'KDE TaskManager is selected only in Plasma sessions'
qsw_assert_contains "$BAR" 'source: "bar/PlasmaTasksBackend.qml"' 'the KDE-only QML import remains in a lazily loaded component'
qsw_assert_contains "$BAR" 'active: root.plasmaSession && root.barOptions.showApplications !== false' 'the Plasma task model is not instantiated when its app indicator is disabled'
qsw_assert_contains "$BAR" 'ToplevelManager.toplevels.values' 'non-Plasma compositors retain the Quickshell toplevel fallback'
qsw_assert_contains "$PLASMA_BACKEND" 'import org.kde.taskmanager as TaskManager' 'Plasma app windows come from KDE libtaskmanager'
qsw_assert_contains "$PLASMA_BACKEND" 'TaskManager.TasksModel' 'the backend uses Plasma unified TasksModel'
qsw_assert_contains "$PLASMA_BACKEND" 'TaskManager.TasksModel.GroupDisabled' 'application grouping can be disabled from Bar preferences'
qsw_assert_contains "$PLASMA_BACKEND" 'groupingWindowTasksThreshold: -1' 'single-window apps remain application group rows'
qsw_assert_contains "$PLASMA_BACKEND" 'filterByScreen: false' 'TaskManager shows the desktop-wide app set in the single Bar'
qsw_assert_contains "$PLASMA_BACKEND" 'filterByCurrentVirtualDesktop: root.barOptions.currentDesktopOnly === true' 'KWin filters the app list against the currently active virtual desktop only when enabled'
qsw_assert_contains "$PLASMA_BACKEND" 'filterMinimized: root.barOptions.showMinimized === false' 'minimized windows remain visible by default and are filtered only when the user disables them'
qsw_assert_contains "$PLASMA_BACKEND" 'filterHidden: root.barOptions.showMinimized === false' 'KWin Wayland hidden/minimized filtering follows the same inverse preference'
qsw_assert_contains "$PLASMA_BACKEND" 'TaskManager.TasksModel.SortAlpha' 'application order remains stable when the active window changes'
qsw_assert_contains "$PLASMA_BACKEND" 'TaskManager.AbstractTasksModel.AppId' 'desktop application identity comes from TaskManager'
qsw_assert_contains "$PLASMA_BACKEND" 'TaskManager.AbstractTasksModel.IsGroupParent' 'group rows are distinguished from individual windows'
qsw_assert_contains "$PLASMA_BACKEND" 'TaskManager.AbstractTasksModel.IsActive' 'the active window state comes from TaskManager roles'
qsw_assert_contains "$PLASMA_BACKEND" 'function onDataChanged()' 'active-window changes refresh the app strip without polling'
qsw_assert_contains "$PLASMA_BACKEND" 'function onRowsInserted()' 'new windows refresh the app strip from model events'
qsw_assert_contains "$PLASMA_ACCESS" 'X-KDE-Wayland-Interfaces=org_kde_plasma_window_management' 'KWin restricted window access is declared in the application entry'
qsw_assert_contains "$PLASMA_ACCESS" 'org.quickshell.widgets.desktop' 'the KWin permission entry uses a stable desktop-file identity'
qsw_assert_contains "$INSTALLER" 'bar_plasma_access" install' 'the project installer registers window-list access in KDE sessions'
qsw_assert_contains "$MODEL" 'status.unreadCount === null' 'Bar does not turn an unknown Gmail count into zero'
qsw_assert_contains "$MODEL" 'return state !== "" && state !== "not_configured"' 'configured Gmail remains visible even before its first successful unread-count response'
qsw_assert_contains "$MODEL" 'function barWidgetLayout(order, widths, progress)' 'Bar widget positions and animated gaps come from a shared testable layout model'
qsw_assert_contains "$MODEL" 'function applicationSlotsForBarWidgetOrder(screenWidth, statusWidths, order, progress, applicationIconSize)' 'application capacity reserves the actual ordered status widgets and gaps'
qsw_assert_contains "$BAR" 'BarModel.barWidgetLayout(widgetOrder,' 'Bar positions every widget from the profile-backed left-to-right order'
qsw_assert_contains "$BAR" 'function widgetX(widgetId)' 'all four Bar widget groups share one ordered coordinate calculation'
qsw_assert_contains "$BAR" 'root.widgetX("applications")' 'the application strip follows the configured horizontal widget order'
qsw_assert_contains "$BAR" 'root.widgetX("keyboard")' 'keyboard layout follows the configured horizontal widget order'
qsw_assert_contains "$BAR" 'root.widgetX("updates")' 'updates follows the configured horizontal widget order'
qsw_assert_contains "$BAR" 'root.widgetX("gmail")' 'Gmail follows the configured horizontal widget order'
qsw_assert_contains "$BAR" 'root.widgetLayout.dividerPositions[modelData]' 'standalone separators follow their independently configured order positions'
qsw_assert_contains "$BAR_OPTIONS" 'currentDesktopOnly: false' 'legacy Bar profiles keep showing applications from every virtual desktop by default'
qsw_assert_contains "$BAR_OPTIONS" '"currentDesktopOnly"' 'current-desktop filtering participates in boolean profile normalization'
qsw_assert_contains "$BAR_OPTIONS" 'function normalizeWidgetOrder(value, source)' 'Bar profile order is normalized against the four supported widget IDs'
qsw_assert_contains "$MODEL" 'function fitRunningApplications(applications, maxSlots)' 'application groups are fitted to a bounded icon strip'
qsw_assert_contains "$MODEL" 'activeOnly.overflowCount = source.length - 1' 'the active application is retained when only one slot is available'
qsw_assert_contains "$MODEL" 'function gmailDisplayText(status)' 'Gmail presentation distinguishes an unknown count from zero'
qsw_assert_contains "$MODEL" 'function gmailNeedsAttention(status)' 'stale or unknown Gmail status is visually warned'
qsw_assert_contains "$MODEL" 'function keyboardIndicatorGlyph(options, status)' 'active keyboard layout selects its own configurable glyph'
qsw_assert_contains "$MODEL" 'function keyboardIndicatorFont(options, status)' 'active keyboard layout selects its own font override'
qsw_assert_contains "$BAR" 'BarModel.keyboardIndicatorFont(root.barOptions, BarStatus)' 'active keyboard layout renders using its own optional Glyph font'
qsw_assert_contains "$BAR" 'text: String(root.barOptions.updatesIcon || "↑")' 'updates indicator renders its profile-backed Glyph'
qsw_assert_contains "$BAR" 'updatesIconEnabled !== false' 'updates Glyph can be hidden independently from the count'
qsw_assert_contains "$BAR" 'updatesIconSize' 'updates Glyph consumes the shared icon primitive size value'
qsw_assert_contains "$BAR" 'updatesIconColor' 'updates Glyph consumes the shared icon primitive color value'
qsw_assert_contains "$MODEL" 'function isKeyboardLayoutSignalLine(line)' 'KDE keyboard D-Bus signals are parsed independently of the UI'
qsw_assert_contains "$MODEL" 'function shouldRefreshAfterResume(checkedAt, now, intervalSeconds)' 'resume refresh respects provider snapshot freshness'
qsw_assert_contains "$BAR" 'BarModel.fitRunningApplications(' 'Bar renders only application groups that fit its available width'
qsw_assert_contains "$BAR" 'model: root.displayApplications' 'application repeater consumes the fitted application list'
qsw_assert_contains "$BAR" 'BarModel.gmailDisplayText(BarStatus.gmail)' 'Gmail label does not fabricate a zero count'
qsw_assert_not_contains "$BAR" 'Variants {' 'Bar is a single surface rather than one copy per monitor'
qsw_assert_contains "$BAR" 'Settings.moduleMonitors || {}).bar' 'the single Bar is placed on its configured module monitor'
qsw_assert_contains "$BAR" 'readonly property var targetScreen' 'the selected output is resolved once for the single Bar surface'
qsw_assert_contains "$BAR" 'screen: targetScreen' 'Bar PanelWindow is bound to the configured output'
qsw_assert_contains "$BAR" 'readonly property var barOptions: BarSettings.normalize(Settings.barSettings)' 'Bar consumes its persisted option map'
qsw_assert_contains "$ROOT/shell.qml" 'Bar { layoutEditMode: shell.layoutEditMode; layoutEditor: moduleLayoutEditorWindow }' 'shell mounts one Bar and connects shared Smart Editing'
qsw_assert_contains "$PLASMA_BACKEND" 'root.barOptions.groupApplications !== false' 'KDE task model reads the application grouping preference'
qsw_assert_contains "$BAR" 'Region { item: root.layoutEditMode ? capsule : (root.applicationListTargetVisible ? appsVisibilitySlot : null) }' 'the running-app strip receives pointer input outside Smart Editing'
qsw_assert_contains "$BAR" 'Region { item: root.layoutEditMode ? null : gmailIndicatorTarget.inputRegion }' 'Gmail keeps its own click region while status icons remain passive' 
qsw_assert_contains "$BAR" 'id: gmailIndicatorTarget' 'Gmail visibility slot owns its animated visual area and click region'
qsw_assert_contains "$BAR" 'id: gmailContent' 'Gmail icon and unread count remain in a dedicated visual Row'
qsw_assert_contains "$BAR" 'interactive: true' 'only the Gmail slot exposes pointer input'
qsw_assert_contains "$BAR" 'Qt.openUrlExternally("https://mail.google.com/")' 'Gmail opens in the desktop default browser'
qsw_assert_contains "$BAR" 'id: layoutDragArea' 'Bar only adds a pointer-capturing drag area during Smart Editing'
qsw_assert_count "$BAR" 'onClicked:' 4 'running app icons, system tray and Gmail expose their own click actions'
qsw_assert_contains "$BAR" 'onClicked: root.activateApplication(appIndicator.modelData)' 'clicking a running app icon requests its window activation'
qsw_assert_contains "$BAR" 'Accessible.role: Accessible.Button' 'running application delegates expose button semantics'
qsw_assert_contains "$BAR" 'BarModel.toplevelForApplication(' 'non-Plasma compositors resolve a real Toplevel to activate'
qsw_assert_contains "$BAR" 'toplevel.activate()' 'non-Plasma running-app clicks request compositor activation'
qsw_assert_contains "$PLASMA_BACKEND" 'function activateApplication(taskRow, appId, launcherUrl, taskTitle)' 'Plasma backend exposes activation by its current task row'
qsw_assert_contains "$PLASMA_BACKEND" 'tasksModel.requestActivate(index)' 'Plasma activation uses the TaskManager model activation request'
qsw_assert_contains "$PLASMA_BACKEND" 'root.resolveTaskIndex(taskRow, appId, launcherUrl, taskTitle)' 'Plasma activation resolves live model rows rather than trusting stale indices'
qsw_assert_contains "$PLASMA_BACKEND" 'root.requestKWinActivation(appId, launcherUrl, taskTitle)' 'KWin fallback is used both for missing and failing TaskManager activation APIs'
qsw_assert_contains "$PLASMA_BACKEND" 'property bool activationFallbackWarningShown: false' 'Plasma QML API gaps use a one-time KWin fallback notice rather than launching another instance'
qsw_assert_contains "$PLASMA_BACKEND" 'scripts/bar/activate_plasma_window.sh' 'Plasma QML API gaps are routed to the existing KWin window activation script'
qsw_assert_contains "$PLASMA_BACKEND" 'taskRow: row' 'each Plasma task group carries its source model row for activation'
qsw_assert_contains "$MODEL" 'function toplevelForApplication(toplevels, appId, targetScreen, firstScreen)' 'the non-Plasma activation target is selected by app identity and monitor'
qsw_assert_contains "$MODEL" 'individual.taskRow = Number(row.taskRow)' 'ungrouped task entries retain their individual activation row' 
qsw_assert_contains "$BAR" 'exclusionMode: ExclusionMode.Ignore' 'Bar does not reserve desktop work area'
qsw_assert_contains "$BAR" 'capsuleWidth: verticalOrientation' 'Bar capsule sizing respects orientation and screen-axis limits'
qsw_assert_contains "$BAR" 'availableScreenWidth - capsuleWidth - 8' 'Bar auto position remains right-aligned with a small edge inset'
qsw_assert_contains "$BAR" 'ToplevelManager.toplevels.values' 'the non-Plasma fallback uses the compositor toplevel model'
qsw_assert_contains "$BAR" 'DesktopEntries.byId(candidates[i])' 'Plasma app icons resolve exact desktop-entry IDs without heuristic misidentification'
qsw_assert_contains "$BAR" 'Accessible.name: overflowOnly' 'application icons retain their readable names for accessibility and diagnostics'
qsw_assert_not_contains "$BAR" 'DesktopEntries.heuristicLookup' 'Bar never substitutes an unrelated icon from fuzzy app-id matching'
qsw_assert_contains "$BAR" 'BarModel.gmailNeedsAttention(BarStatus.gmail)' 'unknown, stale, or disconnected Gmail status is rendered with warning emphasis'
qsw_assert_contains "$BAR" 'BarModel.keyboardIndicatorGlyph(root.barOptions, BarStatus)' 'keyboard indicator uses the selected layout glyph override'
qsw_assert_contains "$BAR" 'gmailIconEnabled' 'Gmail glyph can be hidden independently from its unread count'
qsw_assert_contains "$BAR" 'gmailCountFontSize' 'Gmail unread count consumes its text primitive size preference'
qsw_assert_contains "$STATUS" 'scripts/gmail' 'Bar reads the existing Gmail integration'
qsw_assert_contains "$STATUS" 'dbus-monitor' 'keyboard layout changes use a session D-Bus signal stream instead of frequent process polling'
qsw_assert_contains "$MODEL" 'member=layoutChanged' 'keyboard layout changes refresh immediately from the KDE D-Bus event'
qsw_assert_contains "$STATUS" 'interval: 15000' 'keyboard layout falls back to a low-frequency poll only when its signal stream is unavailable'
qsw_assert_contains "$STATUS" 'Qt.ApplicationSuspended' 'Bar remembers system suspension before refreshing on resume'
qsw_assert_contains "$STATUS" 'interval: 120000' 'available updates are rechecked every two minutes while the indicator is enabled'
qsw_assert_contains "$STATUS" 'function refreshAfterResume()' 'Bar refreshes stale status providers after resume'
qsw_assert_contains "$STATUS" 'keyboardSignalMonitorHealthyTimer.restart()' 'keyboard D-Bus monitor resets its retry backoff only after a healthy minute'
qsw_assert_contains "$STATUS" 'var delays = [1000, 2000, 5000, 10000, 30000]' 'failed keyboard monitor restarts use bounded exponential backoff'
qsw_assert_contains "$STATUS" 'onExited: {' 'keyboard D-Bus monitor retries after an unexpected child-process exit'
qsw_assert_contains "$STATUS" 'Qt.ApplicationActive' 'Bar schedules provider recovery only after the shell returns to the active state'
qsw_assert_contains "$STATUS" 'BarModel.shouldRefreshAfterResume(root.gmail.lastCheckedAt, now, 300)' 'Gmail is only re-polled on resume when its successful snapshot is stale'
qsw_assert_contains "$STATUS" 'import "../js/bar/BarModel.js" as BarModel' 'status service imports shared testable provider scheduling rules'
qsw_assert_contains "$STATUS" 'gmailState !== "not_configured"' 'unconfigured Gmail is not probed again after every resume'
qsw_assert_delimiter_balance "$SUITE" 'Bar running-apps QML suite delimiters'
qsw_assert_delimiter_balance "$BAR" 'Bar QML delimiters'
qsw_assert_delimiter_balance "$PLASMA_BACKEND" 'Plasma TaskManager backend QML delimiters'
qsw_assert_delimiter_balance "$STATUS" 'Bar status service delimiters'
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_bar_running_apps_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || { echo 'Bar running-apps QML suite must be registered exactly once' >&2; exit 1; }
bash -n "$RUNNER" "$ROOT/tests/infrastructure/test_bar_running_apps_qml_suite.sh"

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected Quickshell runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit 1; }
    printf 'SKIP: Bar running-apps QML suite not executed: %s\n' "$binary"
fi
printf 'Bar running-apps QML suite: seventy-four production-model and display-style runtime cases registered and guarded: OK\n'

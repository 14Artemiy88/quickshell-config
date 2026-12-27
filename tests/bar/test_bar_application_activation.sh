#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
BAR="$ROOT/components/Bar.qml"
PLASMA="$ROOT/components/bar/PlasmaTasksBackend.qml"
MODEL="$ROOT/js/bar/BarModel.js"
SUITE="$ROOT/tests/qml/bar/running_apps.qml"

qsw_assert_contains "$BAR" 'onClicked: root.activateApplication(appIndicator.modelData)' 'a running-app click is routed to the shared activation handler'
qsw_assert_contains "$BAR" 'function activateApplication(application)' 'Bar has one activation dispatcher for both backends'
qsw_assert_contains "$BAR" 'backend.activateApplication(application.taskRow, application.appId, application.launcherUrl, application.taskTitle)' 'Plasma activation uses the source TaskManager row'
qsw_assert_contains "$BAR" 'if (toplevel.minimized === true) toplevel.minimized = false' 'non-Plasma minimized windows are restored before activation'
qsw_assert_contains "$BAR" 'toplevel.activate()' 'non-Plasma activation uses the public Quickshell Toplevel API'
qsw_assert_contains "$BAR" 'Region { item: root.layoutEditMode ? capsule : (root.applicationListTargetVisible ? appsVisibilitySlot : null) }' 'the application strip is an input region outside edit mode'
qsw_assert_contains "$BAR" 'Region { item: root.layoutEditMode ? null : gmailIndicatorTarget.inputRegion }' 'the Gmail click region is retained alongside app icons'
qsw_assert_contains "$BAR" 'enabled: root.applicationListTargetVisible && !appIndicator.overflowOnly && !root.layoutEditMode' 'overflow-only slots do not request an unrelated window activation'

qsw_assert_contains "$PLASMA" 'import Quickshell' 'Plasma backend imports the Quickshell singleton used by the KWin fallback launcher'
qsw_assert_contains "$PLASMA" 'function activateApplication(taskRow, appId, launcherUrl, taskTitle)' 'Plasma activation resolves the live task model row at click time'
qsw_assert_contains "$PLASMA" 'function resolveTaskIndex(taskRow, appId, launcherUrl, taskTitle)' 'Plasma re-resolves stale task rows against the live model before activation'
qsw_assert_contains "$PLASMA" 'function taskRowMatches(index, appId, launcherUrl, grouped)' 'Plasma activation verifies app identity and grouping before using a row'
qsw_assert_contains "$PLASMA" 'function taskTitleMatchScore(actualValue, expectedValue)' 'ungrouped task entries are disambiguated by the clicked window title'
qsw_assert_contains "$PLASMA" 'tasksModel.index(row, 0)' 'Plasma activation builds fresh QModelIndexes rather than caching stale indices'
qsw_assert_contains "$PLASMA" 'typeof tasksModel.requestActivate !== "function"' 'older TaskManager QML exports are detected safely'
qsw_assert_contains "$PLASMA" 'tasksModel.requestActivate(index)' 'Plasma calls the supported TaskManager activation request when exposed'
qsw_assert_contains "$PLASMA" 'scripts/bar/activate_plasma_window.sh' 'Plasma versions without a QML invokable use the KWin activation fallback'
qsw_assert_contains "$PLASMA" 'function requestKWinActivation(appId, launcherUrl, taskTitle)' 'the KWin fallback is also used if the TaskManager activation method throws'
qsw_assert_contains "$PLASMA" 'return false' 'invalid or unsupported task activation fails without launching a duplicate instance'
qsw_assert_contains "$PLASMA" 'taskRow: row' 'each task group keeps its source row through app aggregation'
qsw_assert_contains "$PLASMA" 'taskTitle: taskTitle' 'Plasma task titles are carried for exact per-window fallback matching'
qsw_assert_contains "$MODEL" 'individual.taskTitle = String(row.taskTitle)' 'ungrouped windows retain their display title for exact activation'

qsw_assert_contains "$MODEL" 'function toplevelForApplication(toplevels, appId, targetScreen, firstScreen)' 'non-Plasma target lookup is monitor-aware and app-specific'
qsw_assert_contains "$MODEL" 'if (toplevel.activated === true) return toplevel' 'the currently focused window is preferred within an app group'
qsw_assert_contains "$MODEL" 'if (rootToplevel.activated === true) activeRoot = rootToplevel' 'active root windows are preferred over inactive fallbacks'
qsw_assert_contains "$SUITE" 'application activation prefers the active window on the Bar monitor' 'activation target resolution has a multi-monitor regression case'
qsw_assert_contains "$SUITE" 'Plasma app groups retain their TaskManager row for activation' 'grouped Plasma rows have an activation mapping regression case'
qsw_assert_contains "$SUITE" 'Plasma ungrouped application entries retain individual TaskManager rows' 'ungrouped Plasma windows have per-window activation mappings'
qsw_assert_contains "$SUITE" 'Plasma AppIds that end in .desktop remain intact for activation identity' 'a legitimate .desktop suffix in AppId is not stripped as a filename extension'
[[ -x "$ROOT/scripts/bar/activate_plasma_window.sh" ]] || { echo 'KWin activation fallback helper is missing or not executable' >&2; exit 1; }

qsw_assert_delimiter_balance "$BAR" 'Bar activation QML delimiters'
qsw_assert_delimiter_balance "$PLASMA" 'Plasma activation QML delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Bar activation QML test delimiters'
qsw_assert_contains "$ROOT/scripts/bar/activate_plasma_window.sh" 'function canonicalIdentity(value)' 'KWin matching preserves the exact TaskManager AppId'
qsw_assert_contains "$ROOT/scripts/bar/activate_plasma_window.sh" 'function canonicalDesktopFile(value)' 'desktop-file identity handles both applications URLs and KWin normalized basenames'
qsw_assert_contains "$ROOT/scripts/bar/activate_plasma_window.sh" 'preserve a legitimate application ID such as org.telegram.desktop' 'KWin normalized desktopFileName preserves meaningful .desktop suffixes'
qsw_assert_contains "$ROOT/scripts/bar/activate_plasma_window.sh" 'return identityScore > 0 ? identityScore + titleScore * 10 : 0' 'a matching title can only disambiguate a window after app identity is confirmed'
bash -n "$ROOT/scripts/bar/activate_plasma_window.sh"

# Exercise the production KWin helper without requiring a live session bus.
helper_tmp="$(mktemp -d)"
trap 'rm -rf -- "$helper_tmp"' EXIT
mkdir -p "$helper_tmp/bin"
cat > "$helper_tmp/bin/dbus-send" <<'MOCK_DBUS_SEND'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$QSW_DBUS_LOG"
joined="$*"
if [[ "$joined" == *org.kde.kwin.Scripting.loadScript* ]]; then
    for argument in "$@"; do
        case "$argument" in
            string:*.js) cp -- "${argument#string:}" "$QSW_CAPTURE_SCRIPT" ;;
        esac
    done
    printf 'uint32 42\n'
fi
MOCK_DBUS_SEND
chmod +x "$helper_tmp/bin/dbus-send"
app_id='org.example.test"; print("not-executed"); ('
launcher='applications:org.example.test.desktop'
title='Test Window "Quoted"'
QSW_DBUS_LOG="$helper_tmp/dbus.log" QSW_CAPTURE_SCRIPT="$helper_tmp/kwin.js" \
PATH="$helper_tmp/bin:$PATH" XDG_RUNTIME_DIR="$helper_tmp" \
    bash "$ROOT/scripts/bar/activate_plasma_window.sh" "$app_id" "$launcher" "$title"
expected_request="$(jq -cn --arg appId "$app_id" --arg launcherUrl "$launcher" --arg taskTitle "$title" '{appId: $appId, launcherUrl: $launcherUrl, taskTitle: $taskTitle}')"
grep -Fq "var request = $expected_request;" "$helper_tmp/kwin.js" || { echo 'KWin fallback must JSON-escape application identity and window title' >&2; exit 1; }
grep -Fq '/Scripting org.kde.kwin.Scripting.loadScript' "$helper_tmp/dbus.log" || { echo 'KWin fallback must load its transient script' >&2; exit 1; }
grep -Fq '/Scripting/Script42 org.kde.kwin.Script.run' "$helper_tmp/dbus.log" || { echo 'KWin fallback must run the loaded script' >&2; exit 1; }
grep -Fq '/Scripting org.kde.kwin.Scripting.unloadScript' "$helper_tmp/dbus.log" || { echo 'KWin fallback must unload its transient script' >&2; exit 1; }
grep -Fq 'workspace.activeWindow = selected;' "$helper_tmp/kwin.js" || { echo 'KWin fallback must focus the selected existing window' >&2; exit 1; }
grep -Fq 'selected.minimized = false' "$helper_tmp/kwin.js" || { echo 'KWin fallback must restore minimized windows' >&2; exit 1; }
printf 'Bar application activation: Plasma TaskManager/KWin fallback, non-Plasma Toplevels, minimized restore, click mask and grouped/ungrouped coverage: OK\n'

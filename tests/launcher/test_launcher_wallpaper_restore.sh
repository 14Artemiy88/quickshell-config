#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
MODULE="$ROOT/js/launcher/LauncherWallpaperPicker.js"

source "$ROOT/tests/lib/assertions.sh"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
MODULE="$ROOT/js/launcher/LauncherWallpaperPicker.js"
qsw_assert_section_contains "$LAUNCHER" 'function acceptWallpaperPickerData(output)' 'function loadWallpaperPickerDataFromDisk()' 'root.scheduleWallpaperRestore()' 'Restore starts after persisted data and startup mutation merge'
for token in 'root.wallpaperRestoreStarted' 'LauncherWallpaperPicker.shouldRestoreAppliedWallpapers(' 'Quickshell.env("XDG_CURRENT_DESKTOP")' 'root.wallpaperRestoreQueue = []' 'LauncherWallpaperPicker.appliedWallpapers(root.wallpaperPickerData)' 'root.wallpaperScreenIndex(candidate.screenName)' 'root.wallpaperApplyIsRestore = true' 'root.wallpaperRestoreQueue' 'root.wallpaperManualPendingApply' 'attempts < 2' 'Quickshell.screens.length === 0' 'wallpaperRestoreTimer.restart()'; do
    qsw_assert_section_contains "$LAUNCHER" 'function scheduleWallpaperRestore()' 'property var appsUnifiedResults:' "$token" "Wallpaper restore: $token"
done
qsw_assert_ancestor_object_contains "$LAUNCHER" 'Process {' 'id: wallpaperApplyProcess' 'if (root.wallpaperApplyIsRestore) {
                root.finishWallpaperRestore(exitCode)
                return' 'Restore completion is separated from manual selection'
qsw_assert_ancestor_object_contains "$LAUNCHER" 'Process {' 'id: wallpaperApplyProcess' 'root.rememberWallpaperUsage(' 'Manual selection usage is recorded in process branch'
qsw_assert_contains "$LAUNCHER" 'new manual choice must win over a queued startup restore' 'Manual selection precedence is documented'
qsw_assert_contains "$LAUNCHER" 'root.wallpaperRestoreQueue = root.wallpaperRestoreQueue.filter(function(item)' 'Manual choice removes stale queued target'
qsw_assert_ancestor_object_contains "$LAUNCHER" 'Process {' 'id: wallpaperApplyProcess' 'root.hideLauncher()' 'Wallpaper apply process has launcher close handling'
qsw_assert_contains "$MODULE" 'function recordSuccessfulApply(' 'Picker persists successful wallpaper apply'
qsw_assert_contains "$MODULE" 'function appliedWallpapers(value)' 'Picker exposes normalized restore targets'
qsw_assert_contains "$MODULE" 'function isPlasmaSession(currentDesktop, sessionDesktop, kdeFullSession, kdeSessionVersion)' 'Wallpaper restore uses the same authoritative desktop detection as the backend'
qsw_assert_contains "$MODULE" 'function shouldRestoreAppliedWallpapers(' 'Plasma-native persistence bypasses Launcher-open replay'
qsw_assert_contains "$MODULE" 'Older v1 files have no `applied` field' 'Legacy wallpaper migration note retained'
echo 'Launcher per-monitor wallpaper restoration: startup loading, legacy migration, async serialized apply and non-interactive completion: OK'

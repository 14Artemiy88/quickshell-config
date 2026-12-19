#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/launcher/wallpaper_preferences.qml"
HELPER="$ROOT/js/launcher/LauncherWallpaperPicker.js"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
SHELL="$ROOT/shell.qml"
SECTION="$ROOT/components/settings/sections/SettingsLauncherSection.qml"
SETTER="$ROOT/scripts/set_wallpaper"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$HELPER" ]] || {
    echo 'Launcher wallpaper preference QML suite, runner, or production helper is missing' >&2
    exit 1
}
[[ "$(grep -Fc 'Test.runCase(' "$SUITE" || true)" -eq 8 ]] || {
    echo 'Launcher wallpaper preference QML suite must contain exactly eight cases' >&2
    exit 1
}
grep -Fq 'Test.finish("launcher-wallpaper-preferences", 8)' "$SUITE" || {
    echo 'Launcher wallpaper preference QML suite result marker is incorrect' >&2
    exit 1
}
qsw_assert_contains "$HELPER" 'function shouldRestoreAppliedWallpapers(' 'QML suite uses production Plasma restore decision'
qsw_assert_contains "$HELPER" 'function isPlasmaSession(' 'QML suite uses authoritative desktop-session detection'
qsw_assert_contains "$LAUNCHER" 'LauncherWallpaperPicker.shouldRestoreAppliedWallpapers(' 'Launcher skips Plasma-native wallpaper replay'
qsw_assert_contains "$LAUNCHER" 'return LauncherWallpaperPicker.effectiveWallpaperDirectory(' 'Live catalogue resolves per-output directories'
qsw_assert_contains "$LAUNCHER" 'onWallpaperSelectedScreenNameChanged:' 'Selected output changes invalidate the current catalogue request'
qsw_assert_contains "$LAUNCHER" 'function onScreensChanged()' 'Display topology changes invalidate the effective catalogue directory'
qsw_assert_contains "$LAUNCHER" 'function onLauncherWallpaperDirectoryOverridesChanged()' 'Override-map changes are observed by the live catalogue'
qsw_assert_contains "$LAUNCHER" 'root.wallpaperCatalogProcessGeneration = root.wallpaperCatalogPendingGeneration' 'Each process run records its generation'
qsw_assert_contains "$LAUNCHER" 'root.wallpaperCatalogCompletedGeneration = Number(parsed.generation)' 'Accepted responses record their completed generation'
qsw_assert_contains "$HELPER" 'function isWallpaperCatalogResponseCurrent(' 'pure response-generation predicate is covered by the QML suite'
qsw_assert_contains "$HELPER" 'function shouldAcceptWallpaperCatalogExit(' 'pure process-exit predicate is covered by the QML suite'
qsw_assert_contains "$LAUNCHER" 'LauncherWallpaperPicker.isWallpaperCatalogResponseCurrent(' 'stale catalogue responses are rejected before state mutation'
qsw_assert_contains "$LAUNCHER" 'LauncherWallpaperPicker.shouldAcceptWallpaperCatalogExit(' 'late process exits cannot overwrite a newer or accepted generation'
qsw_assert_contains "$LAUNCHER" 'wallpaperCatalogProcess.running,' 'Process exit guard reads the local QML Process id'
if grep -Fq 'root.wallpaperCatalogProcess.running' "$LAUNCHER"; then
    echo 'Process id must not be accessed as a root property' >&2
    exit 1
fi
qsw_assert_contains "$LAUNCHER" 'root.wallpaperCatalogCompletedGeneration))' 'completed-generation state remains part of the exit guard' 
[[ "$(grep -Fc 'id: wallpaperCatalogProcess' "$LAUNCHER" || true)" -eq 1 ]] || {
    echo 'Per-monitor catalogue switching must reuse exactly one wallpaperCatalogProcess' >&2
    exit 1
}
qsw_assert_contains "$SETTER" 'screenForConnector(outputConnector)' 'Plasma wallpaper backend resolves screens by stable connector'
qsw_assert_contains "$SUITE" 'Per-output wallpaper directory overrides persist, replace cleanly and reset with the Launcher profile' 'QML suite covers the profile lifecycle'
qsw_assert_contains "$SUITE" 'Per-output wallpaper directory helpers normalize maps, resolve exact connector overrides and expand legacy paths' 'QML suite covers pure path resolution helpers'
qsw_assert_contains "$SUITE" 'Selected output resolves its own catalogue and catalogue generations reject stale responses' 'QML suite covers selected-output catalogue switching'
qsw_assert_contains "$SUITE" 'pure stale-generation guard runs before catalogue state can be replaced' 'QML suite covers generation-before-mutation ordering'
qsw_assert_contains "$SUITE" 'stale process-exit guard runs before catalogue error state can be replaced' 'QML suite covers exit-before-error mutation ordering'
qsw_assert_contains "$SUITE" 'per-monitor switching reuses exactly one catalogue Process' 'QML suite guards against per-monitor process proliferation'
qsw_assert_contains "$SUITE" 'Wallpaper Settings editor exposes unique outputs and safely retains disconnected or ambiguous entries' 'QML suite covers per-monitor Settings inventory and retention'
qsw_assert_contains "$SUITE" 'Per-monitor catalogues preserve full-path favourites and isolate recent, random and applied state by connector' 'QML suite covers data isolation across different monitor directories'
qsw_assert_contains "$SUITE" 'late response from a cancelled older directory is rejected' 'QML suite tests stale catalogue response rejection'
qsw_assert_contains "$SUITE" 'late exit from an older directory cannot publish an error' 'QML suite tests stale catalogue process-exit rejection'
qsw_assert_contains "$SUITE" 'editing returns a new map without mutating the original' 'QML suite checks immutable path editing'
qsw_assert_contains "$SUITE" 'empty field clears only the selected connector override' 'QML suite checks exact-key clearing'
qsw_assert_contains "$HELPER" 'function directoryOverrideInventory(' 'production helper classifies connected, ambiguous and disconnected outputs'
qsw_assert_contains "$HELPER" 'function setDirectoryOverride(' 'production helper immutably edits and clears exact map entries'
qsw_assert_contains "$HELPER" 'function isWallpaperTargetScreen(' 'physical target indicator uses a pure selected-connector resolver'
qsw_assert_contains "$SHELL" 'id: wallpaperTargetIndicatorSurfaces' 'ShellRoot owns one target-indicator surface per connected screen'
qsw_assert_contains "$SHELL" 'model: shell.launcherWallpaperTargetIndicatorActive ? Quickshell.screens : []' 'target-indicator surfaces are created only while the wallpaper picker is active'
qsw_assert_contains "$SHELL" 'launcherLoader.item.launcherOpen === true' 'target frame is hidden when Launcher is closed'
qsw_assert_contains "$SHELL" 'launcherLoader.item.mode === launcherLoader.item.modeApps' 'target frame is restricted to the Apps launcher mode'
qsw_assert_contains "$SHELL" 'launcherLoader.item.wallpaperPickerActive === true' 'target frame is scoped to the active wallpaper picker'
qsw_assert_contains "$SHELL" 'LauncherWallpaperPicker.isWallpaperTargetScreen(' 'target indication follows the selected physical connector only'
qsw_assert_contains "$SHELL" 'property bool selectedWallpaperTarget:' 'each physical surface resolves its own connector identity'
qsw_assert_contains "$SHELL" 'opacity: wallpaperTargetIndicatorSurface.selectedWallpaperTarget ? 1 : 0' 'target frame fades between the physical output surfaces'
qsw_assert_contains "$SHELL" 'NumberAnimation { duration: 140;' 'target frame movement is animated without extra processes'
qsw_assert_contains "$SHELL" 'WlrLayershell.layer: WlrLayer.Overlay' 'target frame stays above the desktop content'
qsw_assert_contains "$SHELL" 'mask: Region {}' 'target frame does not intercept pointer input'
qsw_assert_contains "$SHELL" 'anchors.margins: 4' 'target frame sits close to physical screen edges'
qsw_assert_contains "$SHELL" 'border.color: Config.accent' 'target frame uses the current accent color'
qsw_assert_contains "$SHELL" 'focusable: false' 'target frame cannot take keyboard focus' 
qsw_assert_contains "$SUITE" 'Physical wallpaper target indication follows only the unique selected connector and stays click-through' 'QML suite covers output-specific frame visibility and safety'
qsw_assert_contains "$SUITE" 'Selected wallpaper connector survives output reorder, disconnect and reconnect' 'QML suite covers the connector lifecycle across hotplug'
qsw_assert_contains "$SUITE" 'the retained override becomes active again for the same connector' 'QML suite covers override reactivation after reconnect'
qsw_assert_contains "$SUITE" 'the applied wallpaper remains associated with the connector identity across data reload' 'QML suite covers per-connector applied state persistence across reload'
qsw_assert_contains "$SECTION" 'LauncherWallpaperPicker.directoryOverrideInventory(' 'Settings rows derive from the production connector inventory helper'
qsw_assert_contains "$SECTION" 'function setWallpaperDirectoryOverride(connectorName, pathValue)' 'Settings edits replace the map and persist through the existing Settings API'
qsw_assert_contains "$SECTION" 'LauncherWallpaperPicker.setDirectoryOverride(' 'Settings edits use the immutable production map updater'
qsw_assert_contains "$SECTION" 'root.wallpaperDirectoryOverrideInventory.ambiguous.length > 0' 'duplicate connector identities are reported rather than made editable'
qsw_assert_contains "$SECTION" 'root.wallpaperDirectoryOverrideInventory.disconnected' 'disconnected connector overrides remain visible'
qsw_assert_contains "$SECTION" 'function onScreensChanged()' 'Settings connector rows refresh when display topology changes'
qsw_assert_contains "$LAUNCHER" 'onWallpaperSelectedScreenNameChanged:' 'changing the selected output invalidates the active catalogue even when both outputs share one directory'
selection_handler="$(sed -n '/onWallpaperSelectedScreenNameChanged:/,/^    }/p' "$LAUNCHER")"
grep -Fq 'root.loadWallpaperCatalog(true)' <<<"$selection_handler" || {
    echo 'Selected-output changes must force a fresh catalogue generation' >&2
    exit 1
}
qsw_assert_contains "$LAUNCHER" 'root.wallpaperCatalogRequestedDirectory === directory' 'unchanged effective directories avoid redundant scans for unrelated map edits'
qsw_assert_contains "$LAUNCHER" 'Quickshell.shellDir + "/scripts/launcher_wallpapers"' 'the single catalogue process reuses the established worker script'
qsw_assert_contains "$LAUNCHER" 'Quickshell.shellDir + "/scripts/set_wallpaper"' 'wallpaper application continues through the established backend adapter'
qsw_assert_contains "$LAUNCHER" 'root.wallpaperApplyPendingScreenName,' 'backend receives the selected connector identity, not only a screen index'
qsw_assert_contains "$SETTER" 'screenForConnector(outputConnector)' 'Plasma resolves the physical output by connector and refuses positional fallback'
qsw_assert_delimiter_balance "$SUITE" 'Launcher wallpaper preference QML suite delimiters'
qsw_assert_delimiter_balance "$SECTION" 'Launcher Settings wallpaper override editor QML delimiters'
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_launcher_wallpaper_preferences_qml_suite.sh"' "$ROOT/CHECK.sh" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Launcher wallpaper preference QML suite must be registered exactly once' >&2
    exit 1
}
bash -n "$RUNNER"

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || {
        printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2
        exit 1
    }
    printf 'SKIP: Launcher wallpaper preference QML suite not executed: %s\n' "$binary"
fi
printf 'Launcher wallpaper preference QML suite: Plasma/session restore policy and wallpaper preference integration registered: OK\n'

#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
APP_MODEL="$ROOT/components/launcher/models/AppModel.qml"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
SETTINGS="$ROOT/components/settings/sections/SettingsLauncherSection.qml"

source "$ROOT/tests/lib/assertions.sh"
APP_MODEL="$ROOT/components/launcher/models/AppModel.qml"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
SETTINGS="$ROOT/components/settings/sections/SettingsLauncherSection.qml"
SEARCH="$ROOT/js/launcher/LauncherAppSearch.js"
qsw_assert_contains "$APP_MODEL" 'DesktopEntries.applications.values || []' 'AppModel uses live desktop-entry values'
qsw_assert_contains "$APP_MODEL" 'LauncherAppSearch.buildApplicationEntries(' 'AppModel delegates to shared result builder'
qsw_assert_contains "$APP_MODEL" 'readonly property int desktopEntryCount: DesktopEntries.applications.values.length' 'Reactive desktop catalog count'
qsw_assert_not_contains "$APP_MODEL" 'desktopEntriesSnapshot' 'No stale desktop-entry snapshot'
qsw_assert_not_contains "$APP_MODEL" 'refreshDesktopEntries' 'No polling refresh path'
qsw_assert_contains "$SEARCH" 'hidden.indexOf(id) >= 0' 'Shared builder excludes hidden apps'
qsw_assert_contains "$SEARCH" 'favoriteIndex: favoriteIndex' 'Shared builder ranks favorites'
qsw_assert_contains "$LAUNCHER" 'property var appsUnifiedResults: {' 'Unified results binding exists'
qsw_assert_contains "$LAUNCHER" 'return root.buildAppsUnifiedResults(
            appModel.applications, root.fuzzyCustomActionsEnabled' 'Unified binding depends on current AppModel applications'
qsw_assert_contains "$LAUNCHER" 'const wallpaperData = root.wallpaperPickerData' 'Wallpaper preference dependency'
qsw_assert_contains "$LAUNCHER" 'const wallpaperEntries = root.wallpaperCatalogEntries' 'Wallpaper catalog dependency'
qsw_assert_contains "$LAUNCHER" 'const wallpaperScreen = root.wallpaperSelectedScreenName' 'Wallpaper selected screen dependency'
qsw_assert_contains "$LAUNCHER" 'function buildAppsUnifiedResults(applicationEntries, fuzzyActionsEnabled, availableCategories, fuzzySchemesEnabled, fuzzyWallpapersEnabled)' 'Unified builder takes explicit application entries'
qsw_assert_contains "$LAUNCHER" 'appModel.desktopEntryCount === 0' 'Empty state distinguishes empty system catalog'
qsw_assert_contains "$SETTINGS" 'if (!needle && !isFavorite && !isHidden) continue' 'Launcher settings empty-search behavior'
qsw_assert_contains "$SETTINGS" 'Пока нет выбранных приложений.' 'Launcher settings compact empty-state message'
echo 'Launcher asynchronous desktop catalog refresh: OK'
echo 'Launcher asynchronous desktop catalog refresh: OK'

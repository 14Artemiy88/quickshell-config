#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplySystemVisual.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SECTION="$ROOT/components/settings/sections/SettingsLauncherSection.qml"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"

# The rounding option has defaults, persistence, validation, and profile-reset wiring.
qsw_assert_contains "$CONFIG" 'property int launcherItemRadius: SettingsDefaults.value("launcherItemRadius")' 'launcher radius Config default'
qsw_assert_contains "$DEFAULTS" 'launcherItemRadius: 11' 'launcher radius profile default'
qsw_assert_contains "$PERSIST" 'launcherItemRadius: config.launcherItemRadius' 'launcher radius snapshot'
qsw_assert_contains "$APPLY" '["launcherItemRadius", 0, 30]' 'launcher radius validation bounds'
qsw_assert_contains "$RESETS" '"launcherItemHeight", "launcherItemRadius", "launcherRadius"' 'launcher radius reset scope'
qsw_assert_contains "$SECTION" 'targetProperty: "launcherItemRadius"' 'launcher radius setting control'
qsw_assert_contains "$SECTION" 'label: "Скругление элементов"' 'launcher radius label'

# Window controls precede list-item controls and stay in their respective framed groups.
qsw_assert_before "$SECTION" 'heading: "Окно лаунчера"' 'heading: "Элемент списка"' 'launcher settings frame order'
qsw_assert_section_contains "$SECTION" 'heading: "Окно лаунчера"' 'heading: "Элемент списка"' 'targetProperty: "launcherRadius"' 'window radius control scope'
qsw_assert_section_contains "$SECTION" 'heading: "Окно лаунчера"' 'heading: "Элемент списка"' 'targetProperty: "launcherBackground"' 'window background control scope'
qsw_assert_section_contains "$SECTION" 'heading: "Элемент списка"' 'heading: "Сквозной поиск"' 'targetProperty: "launcherItemHeight"' 'list item height control scope'
qsw_assert_section_contains "$SECTION" 'heading: "Элемент списка"' 'heading: "Сквозной поиск"' 'targetProperty: "launcherItemRadius"' 'list item radius control scope'
if grep -Eq 'text: "Элементы и фон"|text: "Внешний вид"' "$SECTION"; then
    echo 'Old duplicated launcher appearance frame still exists' >&2
    exit 1
fi
[[ "$(grep -Fc 'targetProperty: "launcherItemHeight"' "$SECTION")" -eq 1 ]]

# Every top-level launcher list delegate plus the shared moving selection frame use the common radius setting.
qsw_assert_count "$LAUNCHER" 'radius: Config.scaledCornerRadius(Config.launcherItemRadius)' 11 'all launcher list delegates share configured radius'

# Keep the query during the exit animation and clear only after the surface is closed.
qsw_assert_contains "$LAUNCHER" 'property bool searchResetPendingAfterClose: false' 'launcher close tracks a pending search reset'
qsw_assert_section_contains "$LAUNCHER" 'function resetLauncherSearchAfterClose() {' 'function handleLauncherSurfaceGeometryChanged() {' 'root.launcherOpen || root.keepWindowDuringClose' 'search reset waits until the surface is fully closed'
qsw_assert_section_contains "$LAUNCHER" 'id: closeWindowTimer' 'property bool launcherSessionHadFocus' 'root.keepWindowDuringClose = false' 'Qt.callLater(root.resetLauncherSearchAfterClose)' 'search reset follows the exit transition'
qsw_assert_section_contains "$LAUNCHER" 'function hideLauncher() {' 'function toggleLauncher() {' 'root.searchResetPendingAfterClose = true' 'hide marks the query for deferred reset'
qsw_assert_section_not_contains "$LAUNCHER" 'function hideLauncher() {' 'function toggleLauncher()' 'searchField.text = ""' 'hide does not clear query during the exit animation'
qsw_assert_section_contains "$LAUNCHER" 'onLauncherOpenChanged: {' 'function handleLauncherSurfaceGeometryChanged()' 'root.searchResetPendingAfterClose = false' 'reopening during close cancels pending search reset'
qsw_assert_section_contains "$LAUNCHER" 'function setMode(newMode) {' 'function activeListForMode' 'Keep a single query while switching tabs' 'tab switching documents query preservation'
qsw_assert_section_not_contains "$LAUNCHER" 'function setMode(newMode) {' 'function activeListForMode' 'searchField.text = ""' 'tab switching must not clear search'

echo 'Launcher item-radius setting and clear-search-on-close: OK'

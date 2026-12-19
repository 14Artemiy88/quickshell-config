#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
TIME="$ROOT/components/settings/sections/SettingsTimeSection.qml"
STYLE="$ROOT/components/settings/groups/SettingsTextStyleEditor.qml"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
APPLY="$ROOT/js/settings/SettingsApplyCore.js"
PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
WIDGET="$ROOT/components/TimeWidget.qml"
MODULE_FRAME="$ROOT/components/primitives/ModuleFrame.qml"
MODULES_SETTINGS="$ROOT/components/settings/sections/SettingsModulesSection.qml"
MODULE_DEFAULTS="$ROOT/js/settings/SettingsMetadata.js"
MODULE_APPLY="$ROOT/js/settings/SettingsApplyState.js"
MODULE_RESETS="$ROOT/js/settings/SettingsResets.js"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
PROFILES="$ROOT/js/settings/SettingsProfiles.js"
RESET_VISIBILITY="$ROOT/js/settings/SettingsResetVisibility.js"
PAGE_HOST="$ROOT/components/settings/SettingsPageHost.qml"
PAGE_HEADING="$ROOT/components/settings/primitives/SettingsPageHeading.qml"
qsw_assert_contains "$TIME" 'import "../groups"' 'clock section imports the shared settings group module'
qsw_assert_contains "$TIME" 'SettingsTextGroup {' 'clock typography uses the shared text group'
qsw_assert_count "$TIME" 'SettingsTextStyleEditor {' 3 'time, date and weekday use three shared text rows'
qsw_assert_count "$TIME" 'showColumnHeaders: true' 1 'clock table renders one shared header row'
for property in clockFont clockFontSize clockTimeColor clockTimeOffsetX clockTimeOffsetY; do
    qsw_assert_contains "$TIME" "$property" "$property remains wired into the shared clock editor"
done
for property in clockDateFont clockDateFontSize clockDateColor clockDateOffsetX clockDateOffsetY \
                clockWeekdayFont clockWeekdayFontSize clockWeekdayColor clockWeekdayOffsetX clockWeekdayOffsetY; do
    qsw_assert_contains "$TIME" "$property" "$property remains wired into the shared clock editor"
done
qsw_assert_contains "$TIME" 'fontPlaceholderText: "Общий LED-шрифт"' 'clock font inheritance remains documented'
qsw_assert_contains "$TIME" 'fontPlaceholderText: "Как у времени"' 'date font continues to inherit the time font'
qsw_assert_not_contains "$TIME" 'showOffsetXColumn: false' 'all clock text roles expose X'
qsw_assert_not_contains "$TIME" 'showOffsetYColumn: false' 'all clock text roles expose Y'
qsw_assert_contains "$STYLE" 'property bool showOffsetYColumn: true' 'shared editor keeps the Y column enabled by default'
qsw_assert_contains "$STYLE" 'root.showOffsetYColumn ? root.offsetColumnWidth : 0' 'Y column width is stable across rows'
qsw_assert_not_contains "$TIME" 'heading: "Отступы и интервалы"' 'obsolete clock padding/spacing group is removed'
qsw_assert_not_contains "$TIME" 'clockPaddingX' 'clock outer padding is no longer a text-position control'
qsw_assert_not_contains "$TIME" 'clockDetailsRightPadding' 'clock detail padding is no longer a text-position control'
for property in clockTimeOffsetX clockTimeOffsetY clockDateOffsetX clockDateOffsetY clockWeekdayOffsetX clockWeekdayOffsetY; do
    qsw_assert_contains "$WIDGET" "Config.$property" "$property moves its corresponding runtime text element"
    qsw_assert_contains "$CONFIG" "property int $property: SettingsDefaults.value(\"$property\")" "$property has a Config default"
    qsw_assert_contains "$DEFAULTS" "$property: 0" "$property has a profile default"
    qsw_assert_contains "$APPLY" "o.$property !== undefined" "$property is applied from profiles"
    qsw_assert_contains "$PERSISTENCE" "$property: config.$property" "$property is included in persistence snapshots"
    qsw_assert_contains "$RESETS" "\"$property\"" "$property is restored by clock reset"
done
qsw_assert_not_contains "$WIDGET" 'clockPaddingX' 'clock widget no longer uses legacy outer padding'
qsw_assert_not_contains "$WIDGET" 'clockColumnSpacing' 'clock widget no longer uses legacy column spacing'
qsw_assert_not_contains "$WIDGET" 'clockDetailsRightPadding' 'clock widget no longer uses legacy right padding'
qsw_assert_contains "$MODULE_FRAME" 'readonly property bool moduleFrameVisible: !moduleName || !Settings.loaded || Settings.moduleFrames[moduleName] !== false' 'clock keeps the normal configurable module frame'
qsw_assert_not_contains "$MODULE_FRAME" 'moduleName !== "time"' 'clock is not forcibly frameless'
qsw_assert_contains "$MODULES_SETTINGS" 'id: frameBox' 'clock retains its module frame toggle'
qsw_assert_not_contains "$MODULES_SETTINGS" 'visible: moduleRow.moduleName !== "time"' 'clock frame toggle is not hidden'
qsw_assert_contains "$MODULE_DEFAULTS" '"time":true' 'clock module frame defaults to enabled'
qsw_assert_contains "$PERSISTENCE" 'var SETTINGS_SCHEMA_VERSION = 7' 'Clock frame restoration remains covered by the current settings schema'
qsw_assert_contains "$MODULE_APPLY" 'Number(o.settingsSchemaVersion || 0) === 1' 'v1781 settings are recognized for Clock frame restoration'
qsw_assert_contains "$MODULE_APPLY" 'frames.time = true' 'v1781 root Clock frame state is restored'
qsw_assert_contains "$MODULE_APPLY" 'profileFrames.time = true' 'v1781 sparse profile Clock frame state is restored'
qsw_assert_not_contains "$MODULE_APPLY" 'frames.time = false' 'profile loading does not force the clock frame off'
qsw_assert_not_contains "$MODULE_RESETS" 'f.time = false' 'clock module reset respects profile frame state'
qsw_assert_not_contains "$MODULE_RESETS" 'owner.moduleFrames.time = false' 'reset-all preserves the profile frame state'
qsw_assert_contains "$REGISTRY" '{ id: "time", saveScope: "clock", subTabs: [] }' 'clock page exposes the clock profile scope'
qsw_assert_contains "$ROOT/js/settings/SettingsScopeRegistry.js" 'if (scope === "clock") return startsWithAny(root, ["clock"])' 'clock fields are included in the canonical Save/Reset scope catalog'
qsw_assert_contains "$PAGE_HOST" 'SettingsPageHeading {' 'clock page uses the shared page heading and actions'
qsw_assert_contains "$PAGE_HEADING" 'root.host.profileController.canSaveScope(root.resolvedSaveScope)' 'page save action follows the resolved clock scope'
qsw_assert_contains "$PAGE_HEADING" 'root.host.profileController.canResetScope(root.resolvedSaveScope)' 'page reset action follows the resolved clock scope'
qsw_assert_contains "$PAGE_HEADING" 'root.host.profileController.canSaveScope("all")' 'global Save All action follows the current profile override state'
qsw_assert_not_contains "$TIME" 'heading: "Цвета текста"' 'separate clock text-color group is removed'
qsw_assert_not_contains "$TIME" 'heading: "День недели"' 'weekday typography is no longer split into a separate group'
echo 'Settings clock text table migration: PASS'

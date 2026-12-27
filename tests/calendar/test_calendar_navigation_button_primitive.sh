#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CALENDAR="$ROOT/components/CalendarWidget.qml"
ICON_BUTTON="$ROOT/components/primitives/HoverIconButton.qml"
SECTION="$ROOT/components/settings/sections/SettingsCalendarSection.qml"
EDITOR="$ROOT/components/settings/groups/SettingsIconStyleEditor.qml"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
APPLY="$ROOT/js/settings/SettingsApplySystemVisual.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
CHECK="$ROOT/CHECK.sh"

qsw_assert_contains "$ICON_BUTTON" 'property int cursorShape: Qt.PointingHandCursor'
qsw_assert_contains "$ICON_BUTTON" 'cursorShape: root.cursorShape'
qsw_assert_contains "$ICON_BUTTON" 'color: root.hovered && root.hoveredIconColor.a > 0.001 ? root.hoveredIconColor' 'hovered icon color override is applied'
qsw_assert_contains "$ICON_BUTTON" 'root.hovered && root.hoverMode === "text" ? root.hoverColor : root.baseColor' 'text hover mode keeps its fallback color' 
qsw_assert_section_count "$CALENDAR" 'height: root.effectiveCalendarTitleHeight' 'model: root.names' 'Primitives.HoverIconButton {' 2 'month navigation uses exactly two shared icon buttons'
qsw_assert_section_count "$CALENDAR" 'height: root.effectiveCalendarTitleHeight' 'model: root.names' 'cursorShape: Qt.PointingHandCursor' 2
qsw_assert_section_count "$CALENDAR" 'height: root.effectiveCalendarTitleHeight' 'model: root.names' 'hoverMode: "text"' 2
for fragment in \
    'iconText: Config.calendarPreviousIcon' 'iconText: Config.calendarNextIcon' \
    'iconSize: Config.calendarPreviousSize' 'iconSize: Config.calendarNextSize' \
    'iconX: Config.calendarPreviousX' 'iconX: Config.calendarNextX' \
    'iconY: Config.calendarPreviousY' 'iconY: Config.calendarNextY' \
    'visible: Config.calendarPreviousEnabled' 'visible: Config.calendarNextEnabled' \
    'iconFontFamily: Config.font' 'onClicked: root.shiftMonth(-1)' 'onClicked: root.shiftMonth(1)'; do
    qsw_assert_section_contains "$CALENDAR" 'height: root.effectiveCalendarTitleHeight' 'model: root.names' "$fragment"
done
qsw_assert_section_contains "$CALENDAR" 'height: root.effectiveCalendarTitleHeight' 'model: root.names' 'Config.calendarPreviousColor' 'previous arrow color is applied at runtime'
qsw_assert_section_contains "$CALENDAR" 'height: root.effectiveCalendarTitleHeight' 'model: root.names' 'Config.calendarNextColor' 'next arrow color is applied at runtime'
qsw_assert_section_not_contains "$CALENDAR" 'height: root.effectiveCalendarTitleHeight' 'model: root.names' 'MouseArea {'

qsw_assert_count "$SECTION" 'SettingsIconStyleEditor {' 4 'calendar navigation arrows, note marker and date-mark action use the shared icon editor'
for token in \
    'iconProperty: "calendarPreviousIcon"' 'sizeProperty: "calendarPreviousSize"' \
    'colorProperty: "calendarPreviousColor"' 'offsetXProperty: "calendarPreviousX"' \
    'offsetYProperty: "calendarPreviousY"' 'enabledProperty: "calendarPreviousEnabled"' \
    'iconProperty: "calendarNextIcon"' 'sizeProperty: "calendarNextSize"' \
    'colorProperty: "calendarNextColor"' 'offsetXProperty: "calendarNextX"' \
    'offsetYProperty: "calendarNextY"' 'enabledProperty: "calendarNextEnabled"'; do
    qsw_assert_contains "$SECTION" "$token" "calendar icon editor exposes $token"
done
qsw_assert_not_contains "$SECTION" 'calendarArrowY' 'obsolete shared Y control is removed from the settings UI'
qsw_assert_count "$SECTION" 'labelWidth: 150' 4 'calendar arrow, note-marker and date-mark labels share the tightened label column'
qsw_assert_contains "$SECTION" 'Text { width: 150; height: parent.height; text:' 'calendar arrow column headers align with the shifted editor columns'
qsw_assert_contains "$SECTION" 'Text { width: 104; height: parent.height; text: "Цвет";' 'calendar color header matches the restored shared color width'
qsw_assert_contains "$SECTION" 'searchPrefix: "calendar-arrow-previous"' 'previous arrow fields are searchable'
qsw_assert_contains "$SECTION" 'searchPrefix: "calendar-arrow-next"' 'next arrow fields are searchable'

for key in calendarPreviousColor calendarNextColor calendarPreviousY calendarNextY calendarPreviousEnabled calendarNextEnabled; do
    case "$key" in
        *Color) qsw_assert_contains "$CONFIG" "property string $key" "Config declares $key" ;;
        *Enabled) qsw_assert_contains "$CONFIG" "property bool $key" "Config declares $key" ;;
        *) qsw_assert_contains "$CONFIG" "property int $key" "Config declares $key" ;;
    esac
    qsw_assert_contains "$DEFAULTS" "$key:" "profile defaults include $key"
    qsw_assert_contains "$PERSIST" "$key: config.$key" "snapshots persist $key"
    qsw_assert_contains "$RESETS" "\"$key\"" "calendar Reset includes $key"
    qsw_assert_contains "$SCOPES" "\"$key\"" "calendar subtab scope includes $key"
done
for token in 'calendarPreviousEnabled' 'calendarNextEnabled' 'calendarPreviousColor' 'calendarNextColor' 'calendarPreviousY' 'calendarNextY'; do
    qsw_assert_contains "$APPLY" "$token" "settings Apply handles $token"
done
qsw_assert_contains "$EDITOR" 'property int colorWidth: 104' 'shared icon primitive restores its former color column width'
qsw_assert_contains "$EDITOR" 'property int colorFieldWidth: 58' 'shared icon primitive restores its former color input width'
qsw_assert_not_contains "$ROOT/components/settings/sections/SettingsVolumeSection.qml" 'colorWidth: 88' 'Volume does not override shared color width'
qsw_assert_not_contains "$ROOT/components/settings/sections/SettingsNetworkSection.qml" 'colorWidth: 126' 'Network does not override shared color width'
qsw_assert_not_contains "$ROOT/components/settings/sections/SettingsNetworkSection.qml" 'colorFieldWidth: 58' 'Network does not override shared color field width'
PROFILES="$ROOT/js/settings/SettingsProfiles.js"
qsw_assert_contains "$PROFILES" 'migrateLegacyCalendarArrowY(profiles[calendarProfileName])' 'named profiles migrate the former shared Y value'
qsw_assert_contains "$PROFILES" 'migrateLegacyCalendarArrowY(legacyOverrides)' 'sparse overrides migrate the former shared Y value'
qsw_assert_contains "$PROFILES" 'if (Object.prototype.hasOwnProperty.call(extras, "calendarArrowY"))' 'legacy root settings migrate the former shared Y value'
qsw_assert_contains "$CHECK" 'test_calendar_navigation_button_primitive.sh'
qsw_assert_delimiter_balance "$SECTION" 'Calendar settings section delimiter balance'
qsw_assert_delimiter_balance "$CALENDAR" 'CalendarWidget delimiter balance'
qsw_assert_delimiter_balance "$ICON_BUTTON" 'HoverIconButton delimiter balance'
node - "$ROOT/js/settings/SettingsProfiles.js" <<'NODE'
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync(process.argv[2], 'utf8').replace(/^\s*\.(?:pragma|import)\s+.*$/gm, '');
const sandbox = {};
vm.runInNewContext(source, sandbox, { filename: 'SettingsProfiles.js' });
const legacy = { calendarArrowY: 7 };
if (sandbox.migrateLegacyCalendarArrowY(legacy) !== true) throw new Error('legacy shared Y was not recognized');
if (legacy.calendarPreviousY !== 7 || legacy.calendarNextY !== 7) throw new Error('legacy shared Y was not copied to both arrows');
if (Object.prototype.hasOwnProperty.call(legacy, 'calendarArrowY')) throw new Error('legacy shared Y key was not removed');
const mixed = { calendarArrowY: -5, calendarPreviousY: 3 };
sandbox.migrateLegacyCalendarArrowY(mixed);
if (mixed.calendarPreviousY !== 3 || mixed.calendarNextY !== -5) throw new Error('explicit per-arrow Y value was not preserved');
const owner = { profileMigrationPending: false };
const oldFlatSnapshot = sandbox.expandStoredSettings(owner, { calendarArrowY: 4 });
if (oldFlatSnapshot.calendarPreviousY !== 4 || oldFlatSnapshot.calendarNextY !== 4) throw new Error('legacy flat settings snapshot was not migrated');
if (!owner.profileMigrationPending) throw new Error('legacy snapshot migration was not marked for persistence');
console.log('Calendar legacy shared-Y profile migration: PASS');
NODE
printf 'Calendar navigation uses all six shared icon settings and shared color-field sizing: OK\n'

#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CALENDAR="$ROOT/components/CalendarWidget.qml"
SECTION="$ROOT/components/settings/sections/SettingsCalendarSection.qml"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplySystemVisual.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
CHECK="$ROOT/CHECK.sh"

for file in "$CALENDAR" "$SECTION" "$CONFIG" "$DEFAULTS" "$PERSIST" "$APPLY" "$RESETS" "$SCOPES"; do
    [[ -s "$file" ]] || { printf 'Missing calendar note icon source: %s\n' "$file" >&2; exit 1; }
done

qsw_assert_contains "$SECTION" 'SettingsIconStyleEditor {' 'calendar event marker uses the shared icon editor'
for token in     'iconProperty: "calendarNoteMarkerIcon"'     'sizeProperty: "calendarNoteMarkerIconSize"'     'colorProperty: "calendarNoteMarkerIconColor"'     'offsetXProperty: "calendarNoteMarkerIconX"'     'offsetYProperty: "calendarNoteMarkerIconY"'     'enabledProperty: "calendarNoteMarkerIconEnabled"'; do
    qsw_assert_contains "$SECTION" "$token" "calendar event marker editor exposes $token"
done
qsw_assert_contains "$SECTION" 'Config.calendarNoteMarkerStyle === "note"' 'editor is shown only for the Glyph note-marker style'
qsw_assert_contains "$SECTION" 'colorSearchLabel: "Цвет значка заметки; пустое значение использует цвет метки даты"' 'color fallback semantics are explained in search metadata'

qsw_assert_contains "$CALENDAR" 'text: Config.calendarNoteMarkerIcon' 'configured Glyph is rendered'
qsw_assert_contains "$CALENDAR" 'font.pixelSize: noteMarker.noteIconPixelSize' 'configured event Glyph size is applied'
qsw_assert_contains "$CALENDAR" 'color: noteMarker.noteIconColor' 'configured color overrides only when non-empty'
qsw_assert_contains "$CALENDAR" 'Config.calendarNoteMarkerIconX' 'configured X offset is applied'
qsw_assert_contains "$CALENDAR" 'Config.calendarNoteMarkerIconY' 'configured Y offset is applied'
qsw_assert_contains "$CALENDAR" 'Config.calendarNoteMarkerIconEnabled' 'visibility is applied to the Glyph marker'
qsw_assert_contains "$CALENDAR" 'String(Config.calendarNoteMarkerIconColor || "").trim().length > 0' 'empty icon color keeps per-date marker color behavior'
qsw_assert_contains "$CALENDAR" 'root.noteMarkerColor(dateKey, Config.accent)' 'past-day marker color remains dynamic'
qsw_assert_contains "$CALENDAR" 'markerStyle !== "note" || Config.calendarNoteMarkerIconEnabled' 'disabled note icon does not leave an invisible marker hit target'

qsw_assert_contains "$SECTION" 'sectionLabel: "Кнопка отметки дня"' 'date-mark action has its own icon-style settings'
for token in 'iconProperty: "calendarMarkDayIcon"' 'sizeProperty: "calendarMarkDayIconSize"' 'colorProperty: "calendarMarkDayIconColor"' 'offsetXProperty: "calendarMarkDayIconX"' 'offsetYProperty: "calendarMarkDayIconY"'; do
    qsw_assert_contains "$SECTION" "$token" "date-mark icon editor exposes $token"
done
qsw_assert_contains "$CALENDAR" 'iconText: Config.calendarMarkDayIcon' 'date-mark button renders the configured glyph'
qsw_assert_contains "$CALENDAR" 'iconSize: Config.calendarMarkDayIconSize' 'date-mark icon size is configurable'
qsw_assert_contains "$CALENDAR" 'iconX: Config.calendarMarkDayIconX' 'date-mark icon X offset is configurable'
qsw_assert_contains "$CALENDAR" 'iconY: Config.calendarMarkDayIconY' 'date-mark icon Y offset is configurable'
qsw_assert_contains "$CALENDAR" 'Config.calendarMarkDayIconColor' 'date-mark icon color is configurable'

for key in calendarNoteMarkerIcon calendarNoteMarkerIconSize calendarNoteMarkerIconColor calendarNoteMarkerIconX calendarNoteMarkerIconY calendarNoteMarkerIconEnabled; do
    case "$key" in
        *Icon) qsw_assert_contains "$CONFIG" "property string $key" "Config declares $key" ;;
        *Color) qsw_assert_contains "$CONFIG" "property string $key" "Config declares $key" ;;
        *Enabled) qsw_assert_contains "$CONFIG" "property bool $key" "Config declares $key" ;;
        *) qsw_assert_contains "$CONFIG" "property int $key" "Config declares $key" ;;
    esac
    qsw_assert_contains "$DEFAULTS" "$key:" "profile defaults include $key"
    qsw_assert_contains "$PERSIST" "$key: config.$key" "snapshots persist $key"
    qsw_assert_contains "$RESETS" "\"$key\"" "calendar Reset includes $key"
    qsw_assert_contains "$SCOPES" "\"$key\"" "calendar subtab scope includes $key"
    qsw_assert_contains "$APPLY" "$key" "settings Apply handles $key"
done
for key in calendarMarkDayIcon calendarMarkDayIconSize calendarMarkDayIconColor calendarMarkDayIconX calendarMarkDayIconY; do
    case "$key" in
        *Icon) qsw_assert_contains "$CONFIG" "property string $key" "Config declares $key" ;;
        *Color) qsw_assert_contains "$CONFIG" "property string $key" "Config declares $key" ;;
        *) qsw_assert_contains "$CONFIG" "property int $key" "Config declares $key" ;;
    esac
    qsw_assert_contains "$DEFAULTS" "$key:" "profile defaults include $key"
    qsw_assert_contains "$PERSIST" "$key: config.$key" "snapshots persist $key"
    qsw_assert_contains "$RESETS" "\"$key\"" "calendar Reset includes $key"
    qsw_assert_contains "$SCOPES" "\"$key\"" "calendar subtab scope includes $key"
    qsw_assert_contains "$APPLY" "$key" "settings Apply handles $key"
done
qsw_assert_contains "$RESETS" 'moduleName === "calendar"' 'calendar module Reset dispatch remains present'
qsw_assert_contains "$SECTION" 'calendarNoteMarkerIconSize", "calendarNoteMarkerIconColor"' 'page dirty-state scope includes all icon fields'
qsw_assert_contains "$CHECK" 'test_calendar_note_marker_icon_primitive.sh' 'regression test is registered'
qsw_assert_delimiter_balance "$CALENDAR" 'CalendarWidget delimiter balance'
qsw_assert_delimiter_balance "$SECTION" 'SettingsCalendarSection delimiter balance'
qsw_assert_delimiter_balance "$APPLY" 'settings Apply delimiter balance'
qsw_assert_delimiter_balance "$RESETS" 'settings Reset delimiter balance'
printf 'Calendar note-marker icon primitive: PASS\n'

#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
QML="$ROOT/components/settings/sections/SettingsCalendarSection.qml"
fail() { echo "Calendar past-days color MorphGeometry: FAIL: $*" >&2; exit 1; }

grep -Fq 'import "../../primitives"' "$QML" || fail "shared MorphGeometry import missing"
MORPH_PATH="$(realpath -m "$(dirname "$QML")/../../primitives/MorphGeometry.qml")"
[[ -f "$MORPH_PATH" ]] || fail "MorphGeometry import does not resolve to components/primitives/MorphGeometry.qml"
for token in \
    'id: calendarPastDaysColorMorph' \
    'id: calendarPastDaysColorContent' \
    'visible: host.currentPageId === "calendar" && host.currentPageSubTabIndex === 1' \
    '&& (Config.calendarPastDaysColorEnabled || normalizedProgress > 0.001)' \
    'fromGeometry: Qt.rect(0, 0, parent.width, 0)' \
    'toGeometry: Qt.rect(0, 0, parent.width, calendarPastDaysColorContent.implicitHeight)' \
    'progress: Config.calendarPastDaysColorEnabled ? 1 : 0' \
    'animationDuration: Config.animationDuration(180, "appearance")' \
    'animationEasing: Config.animationEasingType("ease-out", Config.calendarPastDaysColorEnabled ? "enter" : "exit")'; do
    grep -Fq "$token" "$QML" || fail "missing $token"
done


source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$QML" 'Calendar settings QML delimiter balance'
for token in \
    'SettingsColorField {' \
    'label: "Цвет прошедших дней и меток заметок"' \
    'targetProperty: "calendarPastDaysColor"' \
    'fromGeometry: Qt.rect(0, 0, parent.width, 0)' \
    'toGeometry: Qt.rect(0, 0, parent.width, calendarPastDaysColorContent.implicitHeight)' \
    'progress: Config.calendarPastDaysColorEnabled ? 1 : 0' \
    'animationDuration: Config.animationDuration(180, "appearance")'; do
    qsw_assert_ancestor_object_contains "$QML" 'MorphGeometry {' 'id: calendarPastDaysColorMorph' "$token" 'past-days color content remains inside its morph'
done
qsw_assert_ancestor_object_count "$QML" 'MorphGeometry {' 'id: calendarPastDaysColorMorph' 'SettingsColorField {' 1 'one color field belongs to the past-days morph'
qsw_assert_ancestor_object_not_contains "$QML" 'MorphGeometry {' 'id: calendarPastDaysColorMorph' 'visible: Config.calendarPastDaysColorEnabled' 'morph child remains alive during exit'
for token in 'checked: Config.calendarPastDaysColorEnabled' 'Config.calendarPastDaysColorEnabled = checked' 'settings.save()'; do
    qsw_assert_ancestor_object_contains "$QML" 'SettingsCheckBox {' 'id: pastDaysColorCheck' "$token" 'past-days toggle keeps binding and persistence'
done
qsw_assert_contains "$ROOT/CHECK.sh" 'test_calendar_past_days_color_morph.sh' 'calendar morph test is registered'
printf 'Calendar past-days color MorphGeometry: OK\n'

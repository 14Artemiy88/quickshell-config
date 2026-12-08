#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SHELL_QML="$ROOT/shell.qml"; SETTINGS="$ROOT/components/settings/sections/SettingsCalendarSection.qml"; CONFIG="$ROOT/Config.qml"
expected='duration: Config.animationCalendarVisibilityStyle === "none" ? 0 : Config.animationDuration(Config.animationCalendarVisibilityStyle === "fade" ? Config.animationCalendarFadeDuration : Config.animationCalendarSlideDuration, "appearance")'
qsw_assert_window_contains "$SHELL_QML" 'id: calendarVisibility' 900 "$expected" 'calendar visibility uses selected duration'
qsw_assert_window_not_contains "$SHELL_QML" 'id: calendarVisibility' 900 'Math.max(Config.animationCalendarSlideDuration, Config.animationCalendarFadeDuration)' 'old max-duration behavior removed'
for token in 'property int animationCalendarSlideDuration: SettingsDefaults.value("animationCalendarSlideDuration")' 'property int animationCalendarFadeDuration: SettingsDefaults.value("animationCalendarFadeDuration")'; do qsw_assert_contains "$CONFIG" "$token"; done
for token in 'targetProperty: "animationCalendarSlideDuration"' 'targetProperty: "animationCalendarFadeDuration"' '["none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]'; do qsw_assert_contains "$SETTINGS" "$token"; done
printf 'Calendar animation duration follows selected style: OK\n'

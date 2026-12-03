#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
section="$ROOT/components/settings/sections/SettingsTimersSection.qml"
timer="$ROOT/components/TimerWidget.qml"
options="$ROOT/components/TimerOptions.qml"
qsw_assert_not_contains "$section" 'Config.animationTimerMorphProfile !== "none"'
for key in timerButtonFadeDuration timerButtonSlideDuration timerButtonIconFadeDuration; do
    qsw_assert_contains "$section" "targetProperty: \"$key\"" "$key editor remains available"
done
qsw_assert_contains "$section" 'heading: "Анимация кнопок таймера"'
qsw_assert_contains "$section" 'label: "Стиль появления кнопок"'
qsw_assert_contains "$section" 'label: "Затухание кнопок (мс)"'
qsw_assert_contains "$section" 'label: "Сдвиг кнопок (мс)"'
qsw_assert_contains "$section" 'label: "Появление/исчезновение иконок (мс)"'
for morph_id in timerIconMorph alarmIconMorph; do
    qsw_assert_section_contains "$timer" "id: $morph_id" $'\n        }' 'Config.animationProfileIsEnabled(Config.animationTimerMorphEnabled, Config.animationTimerMorphProfile)'
    qsw_assert_section_contains "$timer" "id: $morph_id" $'\n        }' 'Config.timerButtonIconFadeDuration'
    qsw_assert_section_not_contains "$timer" "id: $morph_id" $'\n        }' 'Config.animationTimerVisibilityStyle'
done
qsw_assert_count "$timer" 'animationStyle: Config.animationTimerVisibilityStyle' 2
qsw_assert_count "$timer" 'animationProfile: Config.animationTimerVisibilityProfile' 2
qsw_assert_count "$timer" 'Config.animationTimerVisibilityStyle === "none" ? 0 : Config.animationDuration(' 2
qsw_assert_contains "$timer" 'Config.timerButtonFadeDuration : Config.timerButtonSlideDuration'
qsw_assert_contains "$options" 'Config.animationTimerOptionsVisibilityStyle'
qsw_assert_contains "$options" 'Config.animationTimerOptionsDuration'
qsw_assert_not_contains "$options" 'Config.animationTimerVisibilityStyle'
printf 'Timer animation controls stay independent: row profile, preset style/durations, icon duration and options popup: OK\n'

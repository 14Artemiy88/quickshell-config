#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
C="$ROOT/Config.qml"; D="$ROOT/js/settings/SettingsDefaults.js"; P="$ROOT/js/settings/SettingsPersistence.js"; A="$ROOT/js/settings/SettingsApplyBehaviour.js"; R="$ROOT/js/settings/SettingsResets.js"; SETTINGS="$ROOT/Settings.qml"; RESET_VISIBILITY="$ROOT/js/settings/SettingsResetVisibility.js"; N="$ROOT/js/settings/SettingsSubTabScopes.js"; SEC="$ROOT/components/settings/sections/SettingsTimersSection.qml"; TIMER="$ROOT/components/TimerWidget.qml"; REG="$ROOT/js/settings/SettingsPageRegistry.js"; SCOPE="$ROOT/js/settings/SettingsScopeRegistry.js"; OPTIONS="$ROOT/components/TimerOptions.qml"
for token in 'property bool animationTimerMorphEnabled: SettingsDefaults.value("animationTimerMorphEnabled")' 'property int animationTimerMorphDuration: SettingsDefaults.value("animationTimerMorphDuration")' 'property string animationTimerMorphProfile: SettingsDefaults.value("animationTimerMorphProfile")'; do qsw_assert_contains "$C" "$token"; done
qsw_assert_contains "$D" 'animationTimerMorphEnabled: true'
qsw_assert_contains "$D" 'animationTimerMorphDuration: 220'
qsw_assert_contains "$D" 'animationTimerMorphProfile: "ease-in-out"'

for key in animationTimerMorphDuration animationTimerMorphProfile; do qsw_assert_contains "$P" "$key: config.$key"; qsw_assert_contains "$R" "\"$key\""; done
qsw_assert_not_contains "$P" 'animationTimerMorphEnabled: config.animationTimerMorphEnabled'
for token in 'animationTimerMorphEnabled' 'var legacyTimerMorphEnabled = o.animationTimerMorphEnabled' 'Config.animationTimerMorphEnabled = true' 'if (legacyTimerMorphEnabled === false)' 'Config.animationTimerMorphProfile = "none"' 'Math.max(0, Math.min(5000, Math.round(timerMorphDuration)))' 'applyMorphProfile(Config, o, "animationTimerMorphProfile")'; do qsw_assert_contains "$A" "$token"; done
qsw_assert_contains "$SCOPE" 'timer: ["timer", "animationTimer"]'
qsw_assert_contains "$RESET_VISIBILITY" 'ScopeRegistry.hasChanges(root, scope, argument)'
qsw_assert_contains "$N" 'prefixes: ["animationTimer", "timerButton"]'
qsw_assert_contains "$REG" '{ id: "timers", saveScope: "timer", subTabs: ["Основные", "Окно окончания", "Иконки", "Разметка", "Анимации", "Опции таймера", "Расписание"] }'
for token in 'heading: "Внутренние переходы таймера"' 'SettingsAnimationGroup {' 'duration: Config.animationTimerMorphDuration' 'profile: Config.animationTimerMorphProfile' 'onDurationEdited:' 'onProfileEdited:'; do qsw_assert_contains "$SEC" "$token"; done
for token in 'animationsEnabled:' 'onAnimationEnabledEdited:' 'Config.animationTimerMorphProfile !== "none"'; do qsw_assert_not_contains "$SEC" "$token"; done
COUNT="$(grep -Foc 'visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 4' "$SEC")"; [[ "$COUNT" -ge 4 ]] || { echo "Timer option gating count expected >=4, got $COUNT" >&2; exit 1; }
COUNT="$(grep -Foc 'height: visible ? 30 : 0' "$SEC")"; [[ "$COUNT" -ge 3 ]] || { echo "Timer conditional row height count expected >=3, got $COUNT" >&2; exit 1; }
qsw_assert_contains "$TIMER" 'readonly property int timerRowMorphDuration: Config.animationDurationForProfile('
for token in 'Config.animationEasingType(Config.animationTimerMorphProfile, "enter")' 'Config.animationEasingType(Config.animationTimerMorphProfile, "exit")' 'Config.animationBezierCurve(Config.animationTimerMorphProfile, "enter")' 'Config.animationBezierCurve(Config.animationTimerMorphProfile, "exit")'; do qsw_assert_contains "$TIMER" "$token"; done
COUNT="$(grep -Foc 'animationProfile: Config.animationTimerMorphProfile' "$TIMER")"; [[ "$COUNT" -ge 3 ]] || { echo "Timer morph profile count expected >=3, got $COUNT" >&2; exit 1; }
ICON_COUNT="$(grep -Foc '!Config.animationProfileIsEnabled(Config.animationTimerMorphEnabled, Config.animationTimerMorphProfile)' "$TIMER")"; [[ "$ICON_COUNT" -eq 2 ]] || { echo "Expected two icon morph gates, got $ICON_COUNT" >&2; exit 1; }
qsw_assert_count "$TIMER" 'animationStyle: Config.animationTimerVisibilityStyle' 2
qsw_assert_count "$TIMER" 'animationProfile: Config.animationTimerVisibilityProfile' 2
qsw_assert_contains "$OPTIONS" 'Config.animationTimerOptionsVisibilityStyle'
qsw_assert_contains "$OPTIONS" 'Config.animationTimerOptionsDuration'
COUNT="$(grep -Foc 'Config.animationTimerOptionsVisibilityProfile' "$OPTIONS")"; [[ "$COUNT" -ge 4 ]] || { echo "Expected >=4 independent popup profile references, got $COUNT" >&2; exit 1; }
echo 'Timer animation settings: defaults, persistence, profile scopes, reset, UI, row/icon/button transitions and independent options popup: OK'

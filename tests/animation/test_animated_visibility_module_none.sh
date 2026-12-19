#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/primitives/AnimatedVisibility.qml"
CONFIG="$ROOT/Config.qml"
OPTIONS="$ROOT/components/TimerOptions.qml"
TIMER="$ROOT/components/TimerWidget.qml"
SHELL_QML="$ROOT/shell.qml"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
GENERAL="$ROOT/components/settings/sections/SettingsInterfaceSection.qml"
APPLY="$ROOT/js/settings/SettingsApplyBehaviour.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
RESETS="$ROOT/js/settings/SettingsResets.js"

# The AnimatedVisibility helper owns the local no-animation decision and
# applies the current visibility immediately when the style changes to none.
qsw_assert_section_contains "$QML" 'function animationAllowed()' 'function applyImmediate(' 'root.activeAnimationStyle !== "none"' 'animationAllowed profile gate'
qsw_assert_section_contains "$QML" 'function animationAllowed()' 'function applyImmediate(' 'root.activeDuration > 0' 'animationAllowed duration gate'
qsw_assert_not_contains "$QML" 'Config.animationsEnabled' 'AnimatedVisibility must not use a global animation gate'
qsw_assert_not_contains "$QML" 'animationAppearanceEnabled' 'obsolete appearance animation gate removed'
qsw_assert_section_contains "$QML" 'function handleAnimationStyleChange()' 'function handleDurationChange()' 'if (root.animationStyle === "none" && !root.showAnimationStyle && !root.hideAnimationStyle)' 'none style handler'
qsw_assert_section_contains "$QML" 'function handleAnimationStyleChange()' 'function handleDurationChange()' 'applyImmediate(root.shown)' 'immediate visibility update'
qsw_assert_not_contains "$QML" 'handleAnimationAvailabilityChange' 'obsolete availability handler removed'

qsw_assert_contains "$CONFIG" 'function animationDuration(baseMs, category)' 'central animation duration'
qsw_assert_not_contains "$CONFIG" 'animationsEnabled' 'global animation flag removed from Config'
qsw_assert_not_contains "$CONFIG" 'animationAppearanceEnabled' 'legacy appearance flag removed from Config'
qsw_assert_not_contains "$CONFIG" 'if (!animationsEnabled) return 0' 'no global duration early-return'
for module in Calendar Mopidy Settings; do
  key="animation${module}VisibilityStyle"
  qsw_assert_contains "$SHELL_QML" "animationStyle: Config.$key" "$module visibility style wiring"
  qsw_assert_contains "$SHELL_QML" "duration: Config.$key === \"none\" ? 0 :" "$module immediate duration"
done
qsw_assert_count "$TIMER" 'animationStyle: Config.animationTimerVisibilityStyle' 2 'timer preset and alarm visibility styles stay independent'
qsw_assert_count "$TIMER" 'animationProfile: Config.animationTimerVisibilityProfile' 2 'timer preset and alarm visibility profiles stay independent'
qsw_assert_count "$TIMER" 'duration: Config.animationTimerVisibilityStyle === "none" ? 0 : Config.animationDuration(' 2 'both timer visibility overlays support immediate mode'
for morph_id in timerIconMorph alarmIconMorph; do
  qsw_assert_section_not_contains "$TIMER" "id: $morph_id" $'\n        }' 'Config.animationTimerVisibilityStyle' "$morph_id must not inherit preset visibility style"
  qsw_assert_section_contains "$TIMER" "id: $morph_id" $'\n        }' 'Config.timerButtonIconFadeDuration' "$morph_id keeps its icon fade duration"
  qsw_assert_section_contains "$TIMER" "id: $morph_id" $'\n        }' 'Config.animationProfileIsEnabled' "$morph_id keeps its profile gate"
done

qsw_assert_section_contains "$OPTIONS" 'function animationsActive()' 'function syncVisualState()' 'Config.animationTimerOptionsVisibilityStyle !== "none"' 'TimerOptions uses its own visibility setting'
qsw_assert_contains "$OPTIONS" 'function onAnimationTimerOptionsVisibilityStyleChanged() { root.syncVisualState() }' 'TimerOptions setting change refresh'
qsw_assert_section_not_contains "$OPTIONS" 'function animationsActive()' 'function syncVisualState()' 'Config.animationTimerVisibilityStyle' 'TimerOptions must not borrow timer visibility style'
qsw_assert_not_contains "$OPTIONS" 'Config.animationsEnabled' 'TimerOptions must not use global animation gate'
qsw_assert_not_contains "$LAUNCHER" 'Config.animationsEnabled' 'Launcher must not use global animation gate'
qsw_assert_contains "$LAUNCHER" 'readonly property int interactionAnimationDuration: Config.animationDurationForProfile(' 'Launcher interaction animation uses its profile duration'
qsw_assert_contains "$LAUNCHER" 'true, Config.animationLauncherMorphProfile,' 'Launcher interaction animation uses the configured profile'
qsw_assert_contains "$LAUNCHER" 'readonly property var interactionAnimationBezierCurve: Config.animationBezierCurve(' 'Launcher interaction animation uses the configured Bezier curve'
qsw_assert_contains "$LAUNCHER" 'duration: root.interactionAnimationDuration' 'Launcher geometry transitions share one profile-driven duration'
qsw_assert_contains "$LAUNCHER" 'easing.bezierCurve: root.interactionAnimationBezierCurve' 'Launcher geometry transitions share the configured curve'

qsw_assert_contains "$REGISTRY" '{ id: "general", saveScope: "", subTabs: ["Профили", "Хранилища"] }' 'General settings page structure'
qsw_assert_not_contains "$REGISTRY" '["Интерфейс", "Анимации", "Профили"]' 'global Animations tab remains removed'
qsw_assert_not_contains "$GENERAL" 'text: "Анимации"' 'global Animations heading remains removed'
qsw_assert_not_contains "$APPLY" 'animationsEnabled' 'legacy animation flag absent from apply behavior'
qsw_assert_not_contains "$APPLY" 'animationAppearanceEnabled' 'legacy appearance flag absent from apply behavior'
qsw_assert_not_contains "$PERSIST" 'animationsEnabled: config.animationsEnabled' 'legacy global flag absent from persistence snapshot'
qsw_assert_not_contains "$PERSIST" 'animationAppearanceEnabled: config.animationAppearanceEnabled' 'legacy appearance flag absent from persistence snapshot'
for key in animationMopidyMorphProfile animationPlayerMorphProfile animationWeatherMorphProfile animationTimerMorphProfile; do
  qsw_assert_contains "$DEFAULTS" "$key: \"ease-in-out\"" "$key default profile"
  qsw_assert_contains "$APPLY" "applyMorphProfile(Config, o, \"$key\")" "$key apply mapping"
done
for module in Mopidy Player Weather Timer; do
  key="animation${module}MorphProfile"
  qsw_assert_contains "$APPLY" "if (legacy${module}MorphEnabled === false)" "$module legacy animation-off migration"
  qsw_assert_contains "$APPLY" "Config.$key = \"none\"" "$module legacy migration target"
done
qsw_assert_contains "$RESETS" 'if (profile[enabledKey] === false)' 'legacy reset flag detection'
qsw_assert_contains "$RESETS" 'config[profileKey] = "none"' 'legacy reset migration target'
qsw_assert_contains "$CONFIG" 'name === "none" || name === "linear" || name === ""' 'neutral profile fallback'
qsw_assert_contains "$ROOT/js/AnimationCurves.js" 'if (name === "none" || name === "linear") return []' 'linear and none curves stay neutral'
qsw_assert_contains "$ROOT/js/AnimationCurves.js" 'function normalizeProfile(profile)' 'animation profile normalizer'

# The SettingsWidget exists as the shell-level owner for page lifecycle.
test -f "$WIDGET"
printf 'Per-module and TimerOptions animation none-gates remain independent: OK\n'

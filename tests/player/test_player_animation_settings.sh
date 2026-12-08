#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
C="$ROOT/Config.qml"; D="$ROOT/js/settings/SettingsDefaults.js"; P="$ROOT/js/settings/SettingsPersistence.js"; A="$ROOT/js/settings/SettingsApplyBehaviour.js"; PRO="$ROOT/js/settings/SettingsProfiles.js"; R="$ROOT/js/settings/SettingsResets.js"; REG="$ROOT/js/settings/SettingsPageRegistry.js"; SCOPE="$ROOT/js/settings/SettingsScopeRegistry.js"; N="$ROOT/js/settings/SettingsSubTabScopes.js"; PAGE="$ROOT/components/settings/pages/SettingsPlayerPage.qml"; SEC="$ROOT/components/settings/sections/SettingsPlayerAnimationSection.qml"; PLAYER="$ROOT/components/Player.qml"
for token in 'property bool animationPlayerMorphEnabled: SettingsDefaults.value("animationPlayerMorphEnabled")' 'property int animationPlayerMorphDuration: SettingsDefaults.value("animationPlayerMorphDuration")' 'property string animationPlayerMorphProfile: SettingsDefaults.value("animationPlayerMorphProfile")'; do qsw_assert_contains "$C" "$token"; done
qsw_assert_contains "$D" 'animationPlayerMorphEnabled: true'
qsw_assert_contains "$D" 'animationPlayerMorphDuration: 180'
qsw_assert_contains "$D" 'animationPlayerMorphProfile: "ease-in-out"'

for key in animationPlayerMorphDuration animationPlayerMorphProfile; do qsw_assert_contains "$P" "$key: config.$key"; qsw_assert_contains "$R" "\"$key\""; done
qsw_assert_not_contains "$P" 'animationPlayerMorphEnabled: config.animationPlayerMorphEnabled'
for token in 'animationPlayerMorphEnabled' 'var legacyPlayerMorphEnabled = o.animationPlayerMorphEnabled' 'Config.animationPlayerMorphEnabled = true' 'if (legacyPlayerMorphEnabled === false)' 'Config.animationPlayerMorphProfile = "none"' 'Math.max(0, Math.min(5000, Math.round(playerMorphDuration)))' 'applyMorphProfile(Config, o, "animationPlayerMorphProfile")'; do qsw_assert_contains "$A" "$token"; done
qsw_assert_contains "$PRO" '.import "SettingsScopeRegistry.js" as ScopeRegistry'
qsw_assert_contains "$SCOPE" 'player: ["player", "animationPlayer"]'
qsw_assert_contains "$REG" '{ id: "player", saveScope: "player", subTabs: ["Общее", "Тишина", "Оставшееся время", "Метаданные", "Иконки", "Прогресс", "Обложка и фон", "Анимация"] }'
qsw_assert_contains "$N" '{ keys: ["animationPlayerMorphDuration", "animationPlayerMorphProfile"] }'
for token in 'SettingsPlayerAnimationSection {' 'objectName: "settings-search-page:player"'; do qsw_assert_contains "$PAGE" "$token"; done
for token in 'currentPageSubTabIndex === 7' 'SettingsAnimationGroup {' 'duration: Config.animationPlayerMorphDuration' 'profile: Config.animationPlayerMorphProfile' 'onDurationEdited:' 'onProfileEdited:' 'root.settings.save()'; do qsw_assert_contains "$SEC" "$token"; done
for token in 'animationsEnabled:' 'onAnimationEnabledEdited:'; do qsw_assert_not_contains "$SEC" "$token"; done
qsw_assert_count "$PLAYER" 'animationDuration: Config.animationDurationForProfile(Config.animationPlayerMorphEnabled, Config.animationPlayerMorphProfile, Config.animationPlayerMorphDuration, "appearance")' 3
qsw_assert_count "$PLAYER" 'animationProfile: Config.animationPlayerMorphProfile' 3
qsw_assert_count "$PLAYER" 'animationProfile: "expressive"' 0
echo 'Player animation settings: defaults, profile persistence, validation, reset, UI routing and 3 live morphs: OK'

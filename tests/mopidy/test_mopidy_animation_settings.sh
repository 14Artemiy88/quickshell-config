#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
C="$ROOT/Config.qml"; D="$ROOT/js/settings/SettingsDefaults.js"; P="$ROOT/js/settings/SettingsPersistence.js"; A="$ROOT/js/settings/SettingsApplyBehaviour.js"; R="$ROOT/js/settings/SettingsResets.js"; PRO="$ROOT/js/settings/SettingsScopeRegistry.js"; N="$ROOT/js/settings/SettingsSubTabScopes.js"; REG="$ROOT/js/settings/SettingsPageRegistry.js"; PAGE="$ROOT/components/settings/pages/SettingsMopidyPage.qml"; SEC="$ROOT/components/settings/sections/mopidy/SettingsMopidyAnimationSection.qml"; PRIM="$ROOT/components/settings/primitives/SettingsAnimationGroup.qml"
for token in 'property bool animationMopidyMorphEnabled: SettingsDefaults.value("animationMopidyMorphEnabled")' 'property int animationMopidyMorphDuration: SettingsDefaults.value("animationMopidyMorphDuration")' 'property string animationMopidyMorphProfile: SettingsDefaults.value("animationMopidyMorphProfile")'; do qsw_assert_contains "$C" "$token"; done
qsw_assert_contains "$D" 'animationMopidyMorphEnabled: true'
qsw_assert_contains "$D" 'animationMopidyMorphDuration: 180'
qsw_assert_contains "$D" 'animationMopidyMorphProfile: "ease-in-out"'

for key in animationMopidyMorphDuration animationMopidyMorphProfile; do qsw_assert_contains "$P" "$key: config.$key"; qsw_assert_contains "$R" "\"$key\""; done
qsw_assert_not_contains "$P" 'animationMopidyMorphEnabled: config.animationMopidyMorphEnabled'
qsw_assert_contains "$P" '"animationMopidyMorphEnabled"'
qsw_assert_contains "$PRO" 'mopidy: ["mopidy", "animationMopidy"]'
qsw_assert_contains "$N" '"animationMopidyMorphDuration", "animationMopidyMorphProfile"'
qsw_assert_contains "$REG" 'subTabs: ["Общее", "Время", "Иконки", "Пусто и недоступен", "Анимация", "Действия мыши"]'
for token in 'MopidySettings.SettingsMopidyAnimationSection {' 'objectName: "settings-search-page:mopidy"'; do qsw_assert_contains "$PAGE" "$token"; done
for token in 'var legacyMopidyMorphEnabled = o.animationMopidyMorphEnabled' 'Config.animationMopidyMorphEnabled = true' 'if (legacyMopidyMorphEnabled === false)' 'Config.animationMopidyMorphProfile = "none"' 'Math.max(0, Math.min(5000, Math.round(mopidyMorphDuration)))' 'applyMorphProfile(Config, o, "animationMopidyMorphProfile")'; do qsw_assert_contains "$A" "$token"; done
for token in 'currentPageSubTabIndex === 4' 'SettingsAnimationGroup {' 'duration: Config.animationMopidyMorphDuration' 'profile: Config.animationMopidyMorphProfile' 'onDurationEdited:' 'onProfileEdited:' 'animationMopidyVisibilityStyle' 'root.settings.save()'; do qsw_assert_contains "$SEC" "$token"; done
for token in 'Включить внутренние переходы' 'onAnimationEnabledChanged' 'onAnimationEnabledEdited:'; do qsw_assert_not_contains "$SEC" "$token"; done
FILES=(MopidyQueueTrackRow.qml MopidyFileBrowser.qml MopidyLibraryView.qml MopidyPlaylistDialog.qml MopidyTopPanel.qml Mopidy.qml)
EXPECT=(2 1 1 1 3 1)
for i in "${!FILES[@]}"; do file="$ROOT/components/mopidy/${FILES[$i]}"; qsw_assert_count "$file" 'animationDuration: Config.animationDurationForProfile(' "${EXPECT[$i]}"; qsw_assert_count "$file" 'animationProfile: Config.animationMopidyMorphProfile' "${EXPECT[$i]}"; done
echo 'Mopidy animation settings: profile defaults, sparse persistence, reset, UI routing and 9 live morph controls: OK'

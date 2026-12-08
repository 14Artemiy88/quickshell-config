#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
config="$ROOT/Config.qml"; defaults="$ROOT/js/settings/SettingsDefaults.js"
apply="$ROOT/js/settings/SettingsApplyBehaviour.js"; persist="$ROOT/js/settings/SettingsPersistence.js"; resets="$ROOT/js/settings/SettingsResets.js"
widget="$ROOT/components/settings/SettingsWidget.qml"; navigation="$ROOT/components/settings/SettingsNavigationController.qml"
registry="$ROOT/js/settings/SettingsPageRegistry.js"; scopes="$ROOT/js/settings/SettingsSubTabScopes.js"; section="$ROOT/components/settings/sections/SettingsVolumeSection.qml"
volumes="$ROOT/components/Volumes.qml"; shell="$ROOT/shell.qml"; check="$ROOT/CHECK.sh"
for token in 'property string animationVolumeStreamsVisibilityStyle: SettingsDefaults.value("animationVolumeStreamsVisibilityStyle")' 'property int volumeStreamsAnimationDuration: SettingsDefaults.value("volumeStreamsAnimationDuration")' 'property string animationVolumeMorphProfile: SettingsDefaults.value("animationVolumeMorphProfile")'; do qsw_assert_contains "$config" "$token"; done
for token in 'animationVolumeStreamsVisibilityStyle: "fade"' 'volumeStreamsAnimationDuration: 250' 'animationVolumeMorphProfile: "ease-in-out"'; do qsw_assert_contains "$defaults" "$token"; done
qsw_assert_contains "$apply" '"animationVolumeStreamsVisibilityStyle"'
qsw_assert_contains "$apply" '["volumeStreamsAnimationDuration", 0, 5000]'
for token in 'animationVolumeStreamsVisibilityStyle: config.animationVolumeStreamsVisibilityStyle' 'animationVolumeMorphProfile: config.animationVolumeMorphProfile' 'animationVolumeStreamsVisibilityProfile: config.animationVolumeStreamsVisibilityProfile' 'volumeStreamsAnimationDuration: config.volumeStreamsAnimationDuration'; do qsw_assert_contains "$persist" "$token"; done
for token in '"animationVolumeStreamsVisibilityStyle"' '"animationVolumeMorphProfile"' '"animationVolumeStreamsVisibilityProfile"' '"volumeStreamsAnimationDuration"'; do
    qsw_assert_section_contains "$resets" 'function resetVolumeSettings' 'function resetTimerSettings' "$token" 'volume reset restores animation settings'
    qsw_assert_section_contains "$resets" '} else if (moduleName === "volumes") {' '} else if (moduleName === "player") {' "$token" 'volume profile reset restores animation settings'
done
qsw_assert_contains "$registry" '{ id: "volume", saveScope: "volume", subTabs: ["Иконки", "Общие", "Полосы", "Потоки", "Адаптивность", "Анимация"] }'
qsw_assert_contains "$scopes" '{ keys: ["animationVolumeStreamsVisibilityStyle", "animationVolumeStreamsVisibilityProfile", "animationVolumeMorphProfile", "volumeStreamsAnimationDuration"] }' 'Volume animation subtab dirty selector'
qsw_assert_contains "$navigation" 'return SettingsSubTabScopes.changeSpec(pageId, sub)' 'Settings navigation delegates dirty selector lookup'
for token in 'visible: host && host.currentPageId === "volume" && host.currentPageSubTabIndex === 5' 'SettingsAnimationGroup {' 'profile: Config.animationVolumeMorphProfile' 'property var values: ["fade", "slideLeft", "slideRight", "slideUp", "slideDown"]' 'Config.animationVolumeStreamsVisibilityStyle' 'Config.animationVolumeStreamsVisibilityProfile' 'Config.volumeStreamsAnimationDuration'; do qsw_assert_contains "$section" "$token"; done
for token in 'readonly property int streamAnimationDuration:' 'Behavior on animatedAdaptiveHeight' 'Behavior on height' 'streamListViewportTargetHeight' 'Config.animationVolumeStreamsVisibilityStyle === "fade"' 'Config.animationVolumeStreamsVisibilityStyle === "slideLeft"' 'Config.animationVolumeStreamsVisibilityStyle === "slideRight"' 'Config.animationVolumeStreamsVisibilityStyle === "slideUp"' 'Config.animationVolumeStreamsVisibilityStyle === "slideDown"' 'Config.animationDurationForProfile(' 'Config.animationEasingType(Config.animationVolumeStreamsVisibilityProfile' 'Config.animationEasingType(Config.animationVolumeMorphProfile' 'Config.animationBezierCurve(Config.animationVolumeStreamsVisibilityProfile' 'Config.animationBezierCurve(Config.animationVolumeMorphProfile'; do qsw_assert_contains "$volumes" "$token"; done
qsw_assert_contains "$shell" 'contentHeight: Math.min(Config.volumeMaxHeight, volumesWidget.animatedAdaptiveHeight)'
qsw_assert_contains "$check" 'run_test "$ROOT/tests/audio/test_volume_stream_animation_settings.sh"'
registration_count="$(grep -Fxc 'run_test "$ROOT/tests/audio/test_volume_stream_animation_settings.sh"' "$check" || true)"
[[ "$registration_count" == 1 ]]
printf 'Volume stream animation settings, profile/reset persistence and animated layout: OK\n'

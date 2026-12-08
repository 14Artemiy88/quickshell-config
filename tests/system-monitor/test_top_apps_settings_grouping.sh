#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "Top Apps settings grouping: FAIL: $*" >&2; exit 1; }
config="$ROOT/Config.qml"
defaults="$ROOT/js/settings/SettingsDefaults.js"
persist="$ROOT/js/settings/SettingsPersistence.js"
apply="$ROOT/js/settings/SettingsApplySystemVisual.js"
resets="$ROOT/js/settings/SettingsResets.js"
ui="$ROOT/components/settings/sections/SettingsCpuRamSection.qml"
widget="$ROOT/components/TopApps.qml"
for key in topAppsCpuHeaderTitle topAppsCpuHeaderSubtitle topAppsRamHeaderTitle topAppsRamHeaderSubtitle; do
    grep -Fq "property string $key:" "$config" || fail "$key Config property missing"
    grep -Fq "$key:" "$defaults" || fail "$key defaults missing"
    grep -Fq "$key: config.$key" "$persist" || fail "$key is not persisted"
    grep -Fq 'o[thname] !== undefined' "$apply" || fail "$key is not restored from settings"
    grep -Fq "$key" "$resets" || fail "$key is not included in module/reset profiles"
    grep -Fq "Config.$key" "$widget" || fail "$key is not used by Top Apps rendering"
done
for role in topAppsCpuTitle topAppsCpuSubtitle topAppsRamTitle topAppsRamSubtitle; do
    for suffix in Font FontSize Color X Y; do
        key="${role}${suffix}"
        grep -Eq "property (string|int) $key([[:space:]]|:)" "$config" || fail "$key Config property missing"
        grep -Fq "$key:" "$defaults" || fail "$key defaults missing"
        grep -Fq "$key: config.$key" "$persist" || fail "$key is not persisted"
        grep -Fq "$key" "$apply" || fail "$key is not restored"
        grep -Fq "$key" "$resets" || fail "$key is not included in reset profiles"
        grep -Fq "$key" "$ui" || fail "$key settings UI is missing"
        grep -Fq "Config.$key" "$widget" || fail "$key is not used by header rendering"
    done
done
source "$ROOT/tests/lib/assertions.sh"
UI="$ROOT/components/settings/sections/SettingsCpuRamSection.qml"
while IFS='|' read -r toggle heading morph guard; do
  qsw_assert_contains "$UI" "text: \"$toggle\"" "Top Apps controlling toggle: $toggle"
  qsw_assert_contains "$UI" "heading: \"$heading\"" "$heading is an explicit SettingsGroup legend"
  if [[ "$morph" == 'topAppsBarGeometryMorph' || "$morph" == 'topAppsBarColorsMorph' ]]; then
    qsw_assert_ancestor_object_contains "$UI" 'MorphGeometry' "id: $morph" "enabled: $guard" "$heading morph follows its controlling option"
  elif [[ "$morph" == "topAppsHeadersMorph" ]]; then
    qsw_assert_ancestor_object_contains "$UI" 'MorphGeometry {' "id: $morph" "progress: Config.$guard ? 1 : 0" "$heading content retains its animation progress"
    qsw_assert_ancestor_object_contains "$UI" 'MorphGeometry {' "id: $morph" 'normalizedProgress > 0.001' "$heading children remain through exit animation"
  else
    qsw_assert_ancestor_object_contains "$UI" 'SettingsGroup' "heading: \"$heading\"" "progress: Config.$guard ? 1 : 0" "$heading group retains its animation progress"
    qsw_assert_ancestor_object_contains "$UI" 'SettingsGroup' "heading: \"$heading\"" 'normalizedProgress > 0.001' "$heading children remain through exit animation"
  fi
done <<'GROUPS'
Показывать заголовки CPU и памяти|Заголовки|topAppsHeadersMorph|topAppsShowHeaders
Показывать полосы нагрузки|Положение и размер полос|topAppsBarGeometryMorph|Config.topAppsShowBars
Показывать полосы нагрузки|Цвета полос нагрузки|topAppsBarColorsMorph|Config.topAppsShowBars
Показывать строку «Система/прочее»|Строка «Система/прочее»|topAppsSystemRemainderMorph|topAppsShowSystemRemainder
GROUPS
for token in 'sectionLabel: "Заголовок CPU"' 'sectionLabel: "Подзаголовок CPU"' 'sectionLabel: "Заголовок памяти"' 'sectionLabel: "Подзаголовок памяти"' 'fontFamilyProperty: "topAppsCpuTitleFont"' 'fontSizeProperty: "topAppsCpuTitleFontSize"' 'fontFamilyProperty: "topAppsCpuSubtitleFont"' 'fontFamilyProperty: "topAppsRamTitleFont"' 'fontFamilyProperty: "topAppsRamSubtitleFont"'; do
  qsw_assert_ancestor_object_contains "$UI" 'MorphGeometry' 'id: topAppsHeadersMorph' "$token" "animated header block contains $token"
done
qsw_assert_ancestor_object_not_contains "$UI" 'MorphGeometry' 'id: topAppsHeadersMorph' 'visible: Config.topAppsShowHeaders' 'header children do not disappear before morph completion'
qsw_assert_ancestor_object_contains "$UI" 'MorphGeometry' 'id: topAppsSystemRemainderMorph' 'Название строки остатка' 'Other row label editor remains in its animated block'
qsw_assert_ancestor_object_contains "$UI" 'MorphGeometry' 'id: topAppsSystemRemainderMorph' 'topAppsSystemRemainderLabelField' 'Other row label field remains in its animated block'
qsw_assert_ancestor_object_not_contains "$UI" 'MorphGeometry' 'id: topAppsSystemRemainderMorph' 'visible: Config.topAppsShowSystemRemainder' 'Other row children do not disappear before morph completion'
echo 'Top Apps settings group legends remain visible while dependent controls morph: OK'
echo "Top Apps settings grouping: OK"

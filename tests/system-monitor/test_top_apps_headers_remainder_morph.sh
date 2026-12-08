#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/settings/sections/SettingsCpuRamSection.qml"

qsw_assert_contains "$QML" 'import "../../primitives"' 'shared MorphGeometry import missing'

for spec in \
  'topAppsHeadersMorph|topAppsHeadersContent|topAppsShowHeaders' \
  'topAppsSystemRemainderMorph|topAppsSystemRemainderContent|topAppsShowSystemRemainder'; do
  IFS='|' read -r morph content toggle <<<"$spec"
  for token in \
    "id: $morph" \
    "id: $content" \
    'fromGeometry: Qt.rect(0, 0, parent.width, 0)' \
    "toGeometry: Qt.rect(0, 0, parent.width, $content.implicitHeight)" \
    "progress: Config.$toggle ? 1 : 0" \
    'animationDuration: Config.animationDuration(180, "appearance")' \
    "animationEasing: Config.animationEasingType(\"ease-out\", Config.$toggle ? \"enter\" : \"exit\")" \
    'normalizedProgress > 0.001'; do
    qsw_assert_ancestor_object_contains "$QML" 'MorphGeometry {' "id: $morph" "$token" "$morph: $token"
  done
  qsw_assert_ancestor_object_not_contains "$QML" 'MorphGeometry {' "id: $morph" "visible: Config.$toggle" "$morph children remain alive during exit morph"
done

for token in \
  'CPU' 'Память' 'Основной заголовок' 'Подзаголовок' \
  'fontFamilyProperty: "topAppsCpuTitleFont"' 'fontSizeProperty: "topAppsCpuTitleFontSize"' \
  'fontFamilyProperty: "topAppsCpuSubtitleFont"' 'fontFamilyProperty: "topAppsRamTitleFont"' \
  'fontFamilyProperty: "topAppsRamSubtitleFont"' \
  'topAppsCpuHeaderTitleField' 'topAppsCpuHeaderSubtitleField' \
  'topAppsRamHeaderTitleField' 'topAppsRamHeaderSubtitleField' \
  'topAppsCpuTitleFontSize' 'topAppsCpuSubtitleFontSize' 'topAppsRamTitleFontSize' 'topAppsRamSubtitleFontSize'; do
  qsw_assert_ancestor_object_contains "$QML" 'MorphGeometry {' 'id: topAppsHeadersMorph' "$token" "header morph content: $token"
done
for token in 'Название строки остатка' 'topAppsSystemRemainderLabelField' 'topAppsSystemRemainderLabel'; do
  qsw_assert_ancestor_object_contains "$QML" 'MorphGeometry {' 'id: topAppsSystemRemainderMorph' "$token" "remainder morph content: $token"
done

qsw_assert_section_contains "$QML" 'heading: "Заголовки"' 'MorphGeometry {' 'text: "Показывать заголовки CPU и памяти"' 'header toggle remains outside morph'
qsw_assert_section_contains "$QML" 'heading: "Заголовки"' 'MorphGeometry {' 'Config.topAppsShowHeaders = checked; settings.save()' 'header toggle save path remains outside morph'
qsw_assert_section_contains "$QML" 'heading: "Строка «Система/прочее»"' 'MorphGeometry {' 'text: "Показывать строку «Система/прочее»"' 'remainder toggle remains outside morph'
qsw_assert_section_contains "$QML" 'heading: "Строка «Система/прочее»"' 'MorphGeometry {' 'Config.topAppsShowSystemRemainder = checked; settings.save()' 'remainder toggle save path remains outside morph'
qsw_assert_not_contains "$QML" 'visible: Config.topAppsShowHeaders && host.currentPageId === "cpuRam"' 'old immediate header visibility guard must remain absent'
qsw_assert_not_contains "$QML" 'visible: Config.topAppsShowSystemRemainder && host.currentPageId === "cpuRam"' 'old immediate remainder visibility guard must remain absent'
printf 'Top Apps headers and System/Other row MorphGeometry integration: OK\n'

#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
colors="$ROOT/components/settings/sections/SettingsColorsSection.qml"
group="$ROOT/components/settings/primitives/SettingsGroup.qml"
field="$ROOT/components/settings/primitives/SettingsColorField.qml"
description="$ROOT/components/settings/primitives/SettingsDescription.qml"
qsw_assert_contains "$colors" 'padding: 8'
qsw_assert_contains "$colors" 'contentSpacing: 5'
qsw_assert_not_contains "$colors" 'headingContentGap: 6'
qsw_assert_contains "$colors" 'height: 30'
qsw_assert_contains "$colors" 'fieldHeight: 26'
qsw_assert_contains "$colors" 'swatchSize: 22'
qsw_assert_contains "$colors" 'height: visible ? implicitHeight : 0' 'hidden optional copy does not reserve a row'
qsw_assert_contains "$group" 'property real headingContentGap: 8'
qsw_assert_contains "$group" 'root.padding + (root.hasHeading ? root.headingContentGap : 0)'
qsw_assert_contains "$group" '(root.hasHeading ? root.headingContentGap : 0)'
qsw_assert_contains "$colors" 'headingActions: Component {'
qsw_assert_contains "$group" 'headingActionsLoader.width + 8' 'legend reserves space for Save/Reset icons'
qsw_assert_contains "$description" 'readonly property bool available: root.descriptionConditionVisible'
qsw_assert_contains "$description" 'root.descriptionConditionVisible'
qsw_assert_contains "$description" 'visible: root.showText || root.height > 0.5'
for relative in SettingsCavaSection SettingsCalendarSection SettingsNetworkSection SettingsCpuRamSection SettingsWeatherAnimationSection SettingsPlayerAnimationSection; do
    file="$ROOT/components/settings/sections/${relative}.qml"
    qsw_assert_contains "$file" 'heading: "Что управляется"' "${relative} retains its explainer frame"
    qsw_assert_contains "$file" 'SettingsDescription {' "${relative} uses the shared field-comment component"
done
printf 'Theme editor compact frame header, collapsed hidden descriptions, and all six animation explainer frames: OK\n'

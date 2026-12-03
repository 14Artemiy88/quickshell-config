#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
widget="$ROOT/components/settings/SettingsWidget.qml"
navigation="$ROOT/components/settings/SettingsNavigationController.qml"
dirty_state="$ROOT/js/settings/SettingsDirtyState.js"
host="$ROOT/components/settings/SettingsPageHost.qml"
page_heading="$ROOT/components/settings/primitives/SettingsPageHeading.qml"
save_button="$ROOT/components/settings/primitives/SettingsSaveButton.qml"
navigation_view="$ROOT/components/settings/SettingsNavigation.qml"
tab_base="$ROOT/components/settings/primitives/SettingsTabBase.qml"
modules="$ROOT/components/settings/sections/SettingsModulesSection.qml"
colors="$ROOT/components/settings/sections/SettingsColorsSection.qml"
qsw_assert_contains "$navigation" 'function settingsTabHasChanges(id)'
qsw_assert_contains "$navigation" 'return SettingsDirtyState.settingsTabHasChanges(root, settings, id)'
qsw_assert_contains "$dirty_state" 'return scope !== "" && settings.hasResetChanges(scope)'
qsw_assert_contains "$navigation" 'function launcherPageHasChanges(pageId)'
qsw_assert_contains "$dirty_state" 'return root.launcherPageHasChanges(pageId)'
qsw_assert_not_contains "$dirty_state" 'launcher: "launcher"' 'Launcher pages do not use a shared dirty marker scope'
qsw_assert_contains "$widget" 'function settingsTabHasChanges(id) { return settingsNavigationController.settingsTabHasChanges(id) }'
qsw_assert_contains "$navigation_view" 'modified: root.host.settingsTabHasChanges(parent.modelData.id)'
for pair in 'modules:modules' 'themes:themes' 'interface:general' 'timers:timer' 'player:player' 'mopidy:mopidy' 'weather:weather' 'cava:cava' 'cpuRam:cpu' 'network:network' 'volume:volume' 'calendar:calendar' 'notifications:notifications' 'settingsWindow:settingsWindow'; do
    tab_id="${pair%%:*}"; scope="${pair#*:}"
    qsw_assert_contains "$dirty_state" "$tab_id: \"$scope\"" "dirty scope mapping exists for $tab_id"
done
qsw_assert_contains "$tab_base" 'property bool modified: false'
qsw_assert_contains "$tab_base" 'visible: root.modified'
qsw_assert_contains "$tab_base" 'color: root.selected ? root.effectiveSelectedTextColor : root.modifiedColor'
qsw_assert_contains "$tab_base" 'anchors.rightMargin: root.horizontalPadding + (root.modified ? 10 : 0)'
double_save='󰆔'
qsw_assert_contains "$page_heading" "iconText: \"$double_save\"" 'Save All uses paired-diskette icon'
for file in "$host" "$modules" "$colors"; do qsw_assert_contains "$file" 'SettingsPageHeading {' 'shared page heading is used'; done
qsw_assert_contains "$save_button" 'property string iconText: "\uf0c7"'
qsw_assert_contains "$save_button" 'iconText: root.iconText'
qsw_assert_contains "$page_heading" 'SettingsSaveButton {'
printf 'Settings tab dirty markers use cached profile overrides; Save All uses paired-diskette icon: OK\n'

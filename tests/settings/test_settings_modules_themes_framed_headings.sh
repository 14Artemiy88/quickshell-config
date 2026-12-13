#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
source "$ROOT/tests/lib/assertions.sh"
heading="$ROOT/components/settings/primitives/SettingsPageHeading.qml"
host="$ROOT/components/settings/SettingsPageHost.qml"
modules="$ROOT/components/settings/sections/SettingsModulesSection.qml"
themes="$ROOT/components/settings/sections/SettingsColorsSection.qml"
for token in 'font.pixelSize: Config.settingsUiSize(15)' 'text: root.host ? root.host.currentPageTitle : ""' 'color: Config.accent' 'SettingsSaveButton {' 'SettingsResetButton {'; do qsw_assert_contains "$heading" "$token" 'shared page heading'; done
qsw_assert_contains "$host" 'SettingsPageHeading {' 'host shared heading'
qsw_assert_contains "$modules" 'SettingsPageHeading {' 'Modules heading'
for token in 'saveScope: "modules"' 'onResetRequested: modulesSection.settings.resetModules()' 'SettingsGroup {' 'showFrame: false' 'padding: 8'; do qsw_assert_contains "$modules" "$token" 'Modules page heading/frame contract'; done
for token in 'SettingsPageHeading {' 'saveScope: "themes"' 'showFrame: true' 'heading: modelData.title' 'delegate: SettingsGroup {'; do qsw_assert_contains "$themes" "$token" 'Themes page heading/frame contract'; done
for file in "$modules" "$themes"; do
    qsw_assert_not_contains "$file" 'heading: "Модули и их расположение"' 'stale Modules/Themes frame legend'
    qsw_assert_not_contains "$file" 'heading: "Темы"' 'stale Themes frame legend'
done
qsw_assert_section_not_contains "$modules" \
    'visible: host && host.currentPageId === "modules" && host.currentPageSubTabIndex === 0' \
    'id: bottomModuleOrderGroup' 'showFrame: true' 'Main Modules control table stays frameless'
qsw_assert_section_contains "$modules" 'id: bottomModuleOrderGroup' 'SettingsSortOrder {' \
    'showFrame: true' 'Bottom z-order editor keeps its intentional frame'
qsw_assert_count "$modules" 'showFrame: true' 1 'only the Bottom z-order editor is framed on the Modules page'

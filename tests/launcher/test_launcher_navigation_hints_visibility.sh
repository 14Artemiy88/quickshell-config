#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
key='launcherShowNavigationHints'; legacy='launcherHideNavigationHints'
config="$ROOT/Config.qml"; defaults="$ROOT/js/settings/SettingsDefaults.js"
apply="$ROOT/js/settings/SettingsApplySystemVisual.js"; persist="$ROOT/js/settings/SettingsPersistence.js"
resets="$ROOT/js/settings/SettingsResets.js"; navigation="$ROOT/components/settings/SettingsNavigationController.qml"
subtabs="$ROOT/js/settings/SettingsSubTabScopes.js"
settings="$ROOT/components/settings/sections/SettingsLauncherSection.qml"; launcher="$ROOT/components/launcher/Launcher.qml"
readme="$ROOT/README.md"
qsw_assert_contains "$config" "property bool $key: SettingsDefaults.value(\"$key\")"
qsw_assert_contains "$defaults" "$key: true"
qsw_assert_contains "$apply" "if (o.$key !== undefined)"
qsw_assert_contains "$apply" "Config.$key = !!o.$key"
qsw_assert_contains "$apply" "$legacy"
qsw_assert_contains "$apply" "Config.$key = true"
qsw_assert_contains "$persist" "$key: config.$key"
qsw_assert_contains "$resets" "\"$key\""
qsw_assert_contains "$resets" 'var launcherDefaultKeys = ["launcherCrossSearchCalculator", "launcherVimKeybinds", "launcherShowNavigationHints"]'
qsw_assert_contains "$resets" 'if (profile[launcherDefaultKey] === undefined && defaults[launcherDefaultKey] !== undefined)' 
qsw_assert_contains "$subtabs" '"launcher": [' 'Launcher dirty-state subtab registry'
qsw_assert_contains "$subtabs" '{ keys: ["launcherVimKeybinds", "launcherShowNavigationHints", "launcherNavigationHintsHeight", "launcherNavigationHintsFont", "launcherNavigationHintsFontSize", "launcherNavigationHintsColor", "launcherNavigationHintsTextX", "launcherNavigationHintsTextY"] }' 'Launcher navigation dirty-state key set'
qsw_assert_contains "$navigation" 'return SettingsSubTabScopes.changeSpec(pageId, sub)' 'controller delegates to shared subtab selectors' 
qsw_assert_contains "$settings" 'label: "Отображать панель подсказок"'
qsw_assert_contains "$settings" "checked: Config.$key"
qsw_assert_contains "$settings" "Config.$key = checked"
qsw_assert_contains "$settings" 'root.settings.save()'
qsw_assert_contains "$settings" 'onLauncherShowNavigationHintsChanged'
qsw_assert_section_not_contains "$settings" 'heading: "Клавиатурная навигация"' 'SettingsGroup {' "$key"
qsw_assert_section_contains "$settings" 'heading: "Панель подсказок"' 'SettingsGroup {' "$key"
qsw_assert_section_contains "$settings" 'heading: "Панель подсказок"' 'SettingsGroup {' 'label: "Отображать панель подсказок"'
qsw_assert_contains "$launcher" "visible: Config.$key"
qsw_assert_contains "$launcher" 'visible: Config.launcherVimKeybinds'
qsw_assert_contains "$readme" 'Отображать панель подсказок'
qsw_assert_contains "$readme" 'отображается по умолчанию'
for file in "$config" "$defaults" "$persist" "$navigation" "$subtabs" "$settings" "$launcher"; do
    qsw_assert_not_contains "$file" "$legacy" 'legacy hide-only property is absent from current UI and persistence'
done
printf 'Launcher navigation hint panel positive visibility, default, persistence, legacy fallback and dirty-state integration: OK\n'

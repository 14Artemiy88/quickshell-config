#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
config="$ROOT/Config.qml"; defaults="$ROOT/js/settings/SettingsDefaults.js"
apply="$ROOT/js/settings/SettingsApplySystemVisual.js"; persist="$ROOT/js/settings/SettingsPersistence.js"
resets="$ROOT/js/settings/SettingsResets.js"; navigation="$ROOT/components/settings/SettingsNavigationController.qml"; subtabs="$ROOT/js/settings/SettingsSubTabScopes.js"
settings="$ROOT/components/settings/sections/SettingsLauncherSection.qml"; launcher="$ROOT/components/launcher/Launcher.qml"
readme="$ROOT/README.md"
qsw_assert_contains "$config" 'property bool launcherVimKeybinds: SettingsDefaults.value("launcherVimKeybinds")' 'Vim navigation remains opt-in'
qsw_assert_contains "$defaults" 'launcherVimKeybinds: false' 'new profiles default Vim navigation to off'
qsw_assert_contains "$apply" 'if (o.launcherVimKeybinds !== undefined)'
qsw_assert_contains "$apply" 'Config.launcherVimKeybinds = !!o.launcherVimKeybinds'
qsw_assert_contains "$persist" 'launcherVimKeybinds: config.launcherVimKeybinds'
qsw_assert_contains "$resets" '"launcherVimKeybinds"'
qsw_assert_contains "$resets" 'var launcherDefaultKeys = ["launcherCrossSearchCalculator", "launcherVimKeybinds", "launcherShowNavigationHints"]'
qsw_assert_contains "$subtabs" '{ keys: ["launcherVimKeybinds", "launcherShowNavigationHints", "launcherNavigationHintsHeight", "launcherNavigationHintsFont", "launcherNavigationHintsFontSize", "launcherNavigationHintsColor", "launcherNavigationHintsTextX", "launcherNavigationHintsTextY"] }' 'Launcher Navigation subtab dirty-state selector'
qsw_assert_contains "$navigation" 'return SettingsSubTabScopes.changeSpec(pageId, sub)' 'navigation controller uses shared dirty-state selectors'
qsw_assert_contains "$settings" 'heading: "Клавиатурная навигация"'
qsw_assert_contains "$settings" 'id: launcherVimKeybindsCheckBox'
qsw_assert_contains "$settings" 'Config.launcherVimKeybinds = checked'
qsw_assert_contains "$settings" 'root.settings.save()'
qsw_assert_contains "$settings" 'Ctrl+J или Ctrl+N'
qsw_assert_contains "$settings" 'Ctrl+K или Ctrl+P'
qsw_assert_count "$launcher" 'Config.launcherVimKeybinds && (event.modifiers & Qt.ControlModifier)' '2' 'both search and Power focus paths honor Vim mode'
for key in Qt.Key_J Qt.Key_N Qt.Key_K Qt.Key_P; do qsw_assert_contains "$launcher" "$key" "Vim navigation key $key"; done
qsw_assert_contains "$launcher" 'root.moveSelectionDown()'
qsw_assert_contains "$launcher" 'root.moveSelectionUp()'
qsw_assert_contains "$launcher" 'event.key === Qt.Key_Tab'
qsw_assert_contains "$launcher" 'root.nextMode()'
qsw_assert_contains "$launcher" 'root.previousMode()'
qsw_assert_contains "$launcher" 'visible: Config.launcherVimKeybinds'
qsw_assert_contains "$launcher" 'Ctrl+J/N ↓  Ctrl+K/P ↑'
qsw_assert_contains "$readme" 'отключена по умолчанию' 'README documents opt-in Vim navigation'
printf 'Launcher optional Vim navigation settings, profile persistence, focus routing and Tab compatibility: OK\n'

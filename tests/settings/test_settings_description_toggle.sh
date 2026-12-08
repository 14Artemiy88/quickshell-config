#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"; DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"; P="$ROOT/js/settings/SettingsPersistence.js"; APPLY="$ROOT/js/settings/SettingsApplyCore.js"; RESETS="$ROOT/js/settings/SettingsResets.js"; SETTINGS="$ROOT/Settings.qml"; SECTION="$ROOT/components/settings/sections/SettingsWindowSection.qml"; PRIMITIVE="$ROOT/components/settings/primitives/SettingsDescription.qml"; SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"; REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
for file in "$CONFIG" "$DEFAULTS" "$P" "$APPLY" "$RESETS" "$SETTINGS" "$SECTION" "$PRIMITIVE" "$SCOPES" "$REGISTRY"; do [[ -f "$file" ]] || { echo "Missing $file" >&2; exit 1; }; done
for file_token in \
 "$CONFIG|property bool settingsShowDescriptions: SettingsDefaults.value(\"settingsShowDescriptions\")" \
 "$DEFAULTS|settingsShowDescriptions: true" \
 "$P|settingsShowDescriptions: config.settingsShowDescriptions !== false" \
 "$APPLY|if (o.settingsShowDescriptions !== undefined) Config.settingsShowDescriptions = o.settingsShowDescriptions !== false" \
 "$RESETS|\"settingsShowDescriptions\"" \
 "$SECTION|checked: Config.settingsShowDescriptions" \
 "$SECTION|Config.settingsShowDescriptions = checked" \
 "$SECTION|settingsWindowColumn.settings.save()" \
 "$SECTION|changeKeys: ({ keys: [\"settingsFont\", \"settingsFontSize\", \"settingsFontScale\", \"settingsUiScale\", \"settingsShowDescriptions\"" \
 "$PRIMITIVE|visible: Config.settingsShowDescriptions && root.descriptionConditionVisible" \
 "$SECTION|text: \"Показывать поясняющие описания\""; do file="${file_token%%|*}"; token="${file_token#*|}"; qsw_assert_contains "$file" "$token"; done
qsw_assert_contains "$REGISTRY" '{ id: "settingsWindow", saveScope: "settingsWindow", subTabs: ["Интерфейс", "Окно настроек", "Вкладки"] }' 'SettingsWindow page registry'
qsw_assert_contains "$SCOPES" '"settingsWindow": [' 'SettingsWindow dirty-state subtab registry'
qsw_assert_contains "$SCOPES" '"settingsShowDescriptions"' 'description toggle participates in SettingsWindow dirty-state scope'
COUNT="$(grep -RohF 'SettingsDescription {' "$ROOT/components/settings/sections" --include='*.qml' | wc -l)"
[[ "$COUNT" -ge 50 ]] || { echo "Expected at least 50 shared optional descriptions, got $COUNT" >&2; exit 1; }
for relative in components/settings/sections/SettingsDashboardSection.qml components/settings/sections/SettingsNotificationsSection.qml components/settings/sections/mopidy/SettingsMopidySection.qml components/settings/sections/mopidy/SettingsMopidyTimeSection.qml; do qsw_assert_contains "$ROOT/$relative" 'SettingsDescription {'; done
GENERAL="$ROOT/components/settings/sections/SettingsGeneralSection.qml"; INTERFACE="$ROOT/components/settings/sections/SettingsInterfaceSection.qml"
qsw_assert_contains "$GENERAL" 'text: root.storagePathsError'; qsw_assert_contains "$GENERAL" 'text: root.storagePathApplyMessage'
for description in 'Меняет размеры окон модулей и текст, не изменяя сохранённые координаты и индивидуальные размеры шрифтов.' '100% сохраняет текущие пропорции скруглений. Изменение масштаба применяется к существующим радиусам, не выравнивая мелкие элементы и внешние рамки в один размер.'; do
    qsw_assert_contains "$INTERFACE" "$description"
    qsw_assert_all_brace_blocks_not_contains "$INTERFACE" 'Text {' "$description" "$description is not inside any raw Text object"
done
printf '%s shared optional descriptions; diagnostic messages remain independent: OK\n' "$COUNT"
echo 'Settings explanatory-description toggle: OK'

#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
P="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyCore.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SETTINGS="$ROOT/Settings.qml"
SECTION="$ROOT/components/settings/sections/SettingsWindowSection.qml"
PRIMITIVE="$ROOT/components/settings/primitives/SettingsDescription.qml"
NETWORK="$ROOT/components/settings/sections/SettingsNetworkSection.qml"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
for file in "$CONFIG" "$DEFAULTS" "$P" "$APPLY" "$RESETS" "$SETTINGS" "$SECTION" "$PRIMITIVE" "$NETWORK" "$SCOPES" "$REGISTRY"; do
    [[ -f "$file" ]] || { echo "Missing $file" >&2; exit 1; }
done

for file_token in \
    "$CONFIG|property bool settingsShowDescriptions: SettingsDefaults.value(\"settingsShowDescriptions\")" \
    "$DEFAULTS|settingsShowDescriptions: true" \
    "$DEFAULTS|settingsDescriptionIcon: \"\"" \
    "$DEFAULTS|settingsDescriptionIconSize: 10" \
    "$P|settingsDescriptionIcon: String(config.settingsDescriptionIcon || \"\")" \
    "$APPLY|if (o.settingsShowDescriptions !== undefined) Config.settingsShowDescriptions = o.settingsShowDescriptions !== false" \
    "$RESETS|\"settingsDescriptionIcon\"" \
    "$SECTION|heading: \"Отображение комментариев\"" \
    "$SECTION|checked: Config.settingsShowDescriptions" \
    "$SECTION|Config.settingsShowDescriptions = checked" \
    "$SECTION|settingsWindowColumn.settings.save()" \
    "$SECTION|settingsDescriptionIconSize" \
    "$SECTION|iconProperty: \"settingsDescriptionIcon\"" \
    "$SECTION|sizeProperty: \"settingsDescriptionIconSize\"" \
    "$SECTION|colorProperty: \"settingsDescriptionIconColor\"" \
    "$SECTION|offsetXProperty: \"settingsDescriptionIconX\"" \
    "$SECTION|offsetYProperty: \"settingsDescriptionIconY\"" \
    "$SECTION|text: \"Показывать все пояснения сразу\"" \
    "$PRIMITIVE|Config.settingsShowDescriptions" \
    "$PRIMITIVE|Component.onCompleted: root.attachToPreviousField()" \
    "$PRIMITIVE|root.targetItem = candidate" \
    "$PRIMITIVE|root.showText" \
    "$PRIMITIVE|visible: root.showText || root.height > 0.5" \
    "$PRIMITIVE|onTargetItemChanged: root.registerTarget()" \
    "$PRIMITIVE|if (target && target.settingsHelpDescription !== root)" \
    "$NETWORK|targetItem: systemMonitorIntervalRow" \
    "$ROOT/components/settings/primitives/SettingsRow.qml|settingsHelpMarkerVisible" \
    "$ROOT/components/settings/primitives/SettingsCheckBox.qml|settingsHelpMarkerVisible" \
    "$ROOT/components/settings/primitives/SettingsRow.qml|backgroundColor: \"transparent\"" \
    "$ROOT/components/settings/primitives/SettingsCheckBox.qml|backgroundColor: \"transparent\"" \
    "$ROOT/components/settings/primitives/SettingsRow.qml|fillOnHover: false" \
    "$ROOT/components/settings/primitives/SettingsCheckBox.qml|fillOnHover: false" \
    "$ROOT/components/settings/primitives/SettingsRow.qml|borderEnabled: false" \
    "$ROOT/components/settings/primitives/SettingsCheckBox.qml|borderEnabled: false" \
    "$ROOT/components/settings/primitives/SettingsButton.qml|property bool borderEnabled: true" \
    "$PRIMITIVE|Behavior on height"; do
    file="${file_token%%|*}"
    token="${file_token#*|}"
    qsw_assert_contains "$file" "$token"
done

qsw_assert_contains "$REGISTRY" '{ id: "settingsWindow", saveScope: "settingsWindow", subTabs: ["Интерфейс", "Окно настроек", "Вкладки"] }' 'SettingsWindow page registry'
qsw_assert_contains "$SCOPES" '"settingsWindow": [' 'SettingsWindow dirty-state subtab registry'
qsw_assert_contains "$SCOPES" '"settingsDescriptionIconSize"' 'description icon style participates in SettingsWindow dirty-state scope'
qsw_assert_not_contains "$SECTION" 'text: "Показывать поясняющие описания"' 'old inline description-toggle row is removed'

qsw_assert_contains "$NETWORK" 'SettingsDescription {' 'Network explanations use the shared info disclosure'
qsw_assert_contains "$NETWORK" 'text: "По умолчанию общий объём считается только за текущую загрузку системы' 'session-total explanation is attached to the new checkbox'
qsw_assert_all_brace_blocks_not_contains "$NETWORK" 'Text {' 'По умолчанию общий объём считается только за текущую загрузку системы' 'new checkbox explanation is not a raw Text paragraph'
qsw_assert_contains "$NETWORK" 'network-interface-accounting' 'network help links to the interface accounting diagnostic'
qsw_assert_contains "$NETWORK" 'не обязан совпадать со статистикой сеанса отдельной программы' 'network help explains interface-level versus application-session totals'
qsw_assert_contains "$NETWORK" '1000 байт на KB' 'network help documents decimal byte units'

COUNT="$(grep -RohF 'SettingsDescription {' "$ROOT/components/settings/sections" --include='*.qml' | wc -l)"
[[ "$COUNT" -ge 50 ]] || { echo "Expected at least 50 shared optional descriptions, got $COUNT" >&2; exit 1; }
for relative in components/settings/sections/SettingsDashboardSection.qml components/settings/sections/SettingsNotificationsSection.qml components/settings/sections/mopidy/SettingsMopidySection.qml components/settings/sections/mopidy/SettingsMopidyTimeSection.qml; do
    qsw_assert_contains "$ROOT/$relative" 'SettingsDescription {'
done
GENERAL="$ROOT/components/settings/sections/SettingsGeneralSection.qml"
INTERFACE="$ROOT/components/settings/sections/SettingsInterfaceSection.qml"
qsw_assert_contains "$GENERAL" 'text: root.storagePathsError'
qsw_assert_contains "$GENERAL" 'text: root.storagePathApplyMessage'
for description in \
    'Меняет размеры окон модулей и текст, не изменяя сохранённые координаты и индивидуальные размеры шрифтов.' \
    '100% сохраняет текущие пропорции скруглений. Изменение масштаба применяется к существующим радиусам, не выравнивая мелкие элементы и внешние рамки в один размер.'; do
    qsw_assert_contains "$INTERFACE" "$description"
    qsw_assert_all_brace_blocks_not_contains "$INTERFACE" 'Text {' "$description" "$description is not inside any raw Text object"
done
printf '%s shared optional descriptions; info markers are individually expandable: OK\n' "$COUNT"
echo 'Settings explanatory-comment toggle and field markers: OK'

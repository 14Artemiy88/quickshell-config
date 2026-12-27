#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SAVE="$ROOT/components/settings/primitives/SettingsSaveButton.qml"
RESET="$ROOT/components/settings/primitives/SettingsResetButton.qml"
BUTTON="$ROOT/components/settings/primitives/SettingsButton.qml"
HEADING="$ROOT/components/settings/primitives/SettingsPageHeading.qml"
HOST="$ROOT/components/settings/SettingsPageHost.qml"
MODULES="$ROOT/components/settings/sections/SettingsModulesSection.qml"
COLORS="$ROOT/components/settings/sections/SettingsColorsSection.qml"
BAR="$ROOT/components/settings/sections/SettingsBarSection.qml"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
for file in "$SAVE" "$RESET" "$BUTTON" "$HEADING" "$HOST" "$MODULES" "$COLORS" "$BAR" "$REGISTRY"; do
  [[ -f "$file" ]] || { printf 'Missing settings save primitive input: %s\n' "$file" >&2; exit 1; }
done

qsw_assert_contains "$SAVE" 'property bool actionAvailable: true' 'save button exposes action availability'
qsw_assert_contains "$SAVE" 'visible: enabled && actionAvailable' 'save button visibility is scoped by action availability'
qsw_assert_contains "$SAVE" 'SettingsButton {' 'save primitive delegates to SettingsButton'
qsw_assert_contains "$SAVE" 'anchors.fill: parent' 'button fills save primitive'
qsw_assert_contains "$SAVE" 'onClicked: root.clicked()' 'click signal is forwarded'
qsw_assert_contains "$SAVE" 'backgroundColor: root.backgroundColor' 'surface color is forwarded'
qsw_assert_contains "$SAVE" 'tooltip: root.tooltip' 'tooltip is forwarded'
qsw_assert_contains "$SAVE" 'width: 30' 'save button width remains 30'
qsw_assert_contains "$SAVE" 'height: 30' 'save button height remains 30'

for file in "$HOST" "$MODULES" "$COLORS" "$HEADING"; do
  if ! grep -Fq 'SettingsPageHeading {' "$file" && ! grep -Fq 'SettingsSaveButton {' "$file"; then
    printf 'FAIL: %s does not use shared page/save primitive\n' "${file##*/}" >&2; exit 1
  fi
  if qsw_assert_contains "$file" $'SettingsButton {\n' 'manual save button marker' 2>/dev/null \
      && qsw_assert_contains "$file" 'iconText: "\uf0c7"' 'manual save icon marker' 2>/dev/null; then
    printf 'FAIL: %s keeps a manual scoped-save button\n' "${file##*/}" >&2; exit 1
  fi
  if qsw_assert_contains "$file" 'backgroundColor: Config.settingsBackground' 'manual save surface marker' 2>/dev/null \
      && qsw_assert_contains "$file" 'iconText: "\uf0c7"' 'manual save icon marker' 2>/dev/null; then
    printf 'FAIL: %s duplicates save-button surface styling\n' "${file##*/}" >&2; exit 1
  fi
done

qsw_assert_contains "$HOST" 'SettingsPageHeading {' 'page host uses shared heading'
qsw_assert_contains "$HEADING" 'actionAvailable: root.canSaveAll' 'heading exposes save-all visibility'
qsw_assert_contains "$HEADING" 'actionAvailable: root.canSavePage' 'heading exposes page-save visibility'
qsw_assert_contains "$HEADING" 'onClicked: root.host.profileController.saveAll()' 'save-all action is wired'
qsw_assert_contains "$HEADING" 'onClicked: root.host.profileController.saveScope(root.resolvedSaveScope)' 'scoped save action is wired'
qsw_assert_contains "$HEADING" 'root.host.profileController.canSaveScope(root.resolvedSaveScope)' 'save availability is scope-aware'
qsw_assert_contains "$MODULES" 'saveScope: "modules"' 'Modules keeps its independent save scope'
qsw_assert_contains "$REGISTRY" '{ id: "bar", saveScope: "bar", subTabs: ["Общие", "Приложения", "Раскладка", "Обновления", "Gmail", "Лоток"] }' 'standalone Bar page owns Bar detail settings'
qsw_assert_contains "$BAR" 'changeKeys: ({ nested: { barSettings: ["orientation"] } })' 'Bar frame dirty state is scoped to its nested setting keys'
qsw_assert_contains "$MODULES" 'host.profileController.canSaveScope("moduleRow", moduleRow.moduleName)' 'module rows query their scoped save state'
qsw_assert_contains "$MODULES" 'host.profileController.canSaveScope("moduleRow", "launcher")' 'Launcher save state is scoped'
qsw_assert_contains "$COLORS" 'saveScope: "themes"' 'colors section declares its save scope'
qsw_assert_contains "$COLORS" 'host.profileController.canSaveScope("colors", modelData.colors)' 'color rows query their scoped save state'
qsw_assert_contains "$HEADING" 'SettingsResetButton {' 'heading retains reset primitive'
qsw_assert_contains "$MODULES" 'showResetButton: true' 'module section exposes reset button'

printf 'Settings Save controls share one primitive and retain scoped visibility/actions: OK\n'

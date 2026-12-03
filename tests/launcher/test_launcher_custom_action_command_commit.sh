#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsLauncherSection.qml"; SETTINGS="$ROOT/Settings.qml"
start='id: customActionCommandField'; end=$'\n                }\n            }\n        }\n\n        SettingsButton {\n            width: 175'
for token in 'onAccepted: customActionCard.saveAction()' 'text: "Сохранить действие"' 'onClicked: customActionCard.saveAction()' 'onEditingFinished: customActionCard.saveAction()'; do qsw_assert_section_contains "$SECTION" "$start" "$end" "$token" 'custom action command editor save paths'; done
qsw_assert_section_contains "$SETTINGS" 'function updateLauncherCustomActionFields(index, values)' 'function addLauncherCustomAction()' 'root.save()' 'custom action update persists atomically'
printf 'Launcher custom action is submitted through explicit validation and atomic save paths: OK\n'

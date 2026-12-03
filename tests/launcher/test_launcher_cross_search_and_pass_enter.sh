#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
L="$ROOT/components/launcher/Launcher.qml"
for token in 'root.mode === root.modePass' 'root.copySelectedPass()' 'model: root.appsUnifiedResults'; do qsw_assert_contains "$L" "$token"; done
qsw_assert_section_not_contains "$L" 'function setMode(newMode)' 'function activeListForMode' 'searchField.clear()'
for token in 'kind: "app"' 'kind: "project"' 'kind: "run"' 'application.entry' 'entry: appEntry' 'Config.launcherCrossSearchProjects' 'Config.launcherCrossSearchRunHistory' 'Config.launcherCrossSearchCalculator' 'Calculator.evaluate(query)'; do qsw_assert_section_contains "$L" 'function buildAppsUnifiedResults' 'AppModel {' "$token"; done
qsw_assert_section_before "$L" 'function buildAppsUnifiedResults' 'AppModel {' 'kind: "app"' 'kind: "project"'
for token in 'kind: "calculator"' 'function copyCalculatorResult(value, expression)' 'function activateAppsSearchResult' 'root.launchProject(result.project)' 'root.runCommand(result.command)' 'String(appDelegate.itemData.project && appDelegate.itemData.project.icon || "")' 'id: runCommandFallback' 'text: ">_"' 'id: projectFolderFallback' 'project.icon || ""' 'visible: appDelegate.itemData' 'String(source).length > 0' 'Quickshell.iconPath(String(appDelegate.entry.icon), true)'; do qsw_assert_contains "$L" "$token"; done
for name in launcherCrossSearchProjects launcherCrossSearchRunHistory launcherCrossSearchCalculator; do
    for file in "$ROOT/Config.qml" "$ROOT/js/settings/SettingsDefaults.js" "$ROOT/js/settings/SettingsPersistence.js" "$ROOT/js/settings/SettingsApplySystemVisual.js" "$ROOT/js/settings/SettingsResets.js" "$ROOT/components/settings/sections/SettingsLauncherSection.qml"; do qsw_assert_contains "$file" "$name"; done
done
echo 'Launcher shared query, Pass Enter and Apps cross-search wiring: OK'

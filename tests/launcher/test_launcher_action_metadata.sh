#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
L="$ROOT/components/launcher/Launcher.qml"
AS="function launcherActionAliases(mode)"; AE="function launcherActionDescription(mode)"
for mode in modeApps modeRun modeWindows modeClipboard modePower modeNetwork modeNix modePass modeProjects modeCalculator; do
    qsw_assert_section_contains "$L" "$AS" "$AE" "case root.$mode:"
done
for term in '"приложения"' '"поиск приложений"' '"shell"' '"командная строка"' '"выполнить"' '"switch"' '"открытые окна"' '"history"' '"история буфера"' '"shutdown"' '"reboot"' '"перезагрузка"' '"wifi"' '"wireless"' '"подключения"' '"nixpkgs"' '"поиск пакетов"' '"password-store"' '"менеджер паролей"' '"workspace"' '"репозитории"' '"calculate"' '"вычислить"'; do qsw_assert_section_contains "$L" "$AS" "$AE" "$term"; done
DS='function launcherActionDescription(mode)'; DE='function builtinActionIdForMode(mode)'
for mode in modeApps modeRun modeWindows modeClipboard modePower modeNetwork modeNix modePass modeProjects modeCalculator; do qsw_assert_section_contains "$L" "$DS" "$DE" "case root.$mode: return"; done
qsw_assert_contains "$L" 'description: root.launcherActionDescription(tab.mode)'
qsw_assert_not_contains "$L" 'description: "Открыть раздел лаунчера"'
qsw_assert_section_contains "$L" 'function activateAppsSearchResult' 'property string calculatorCopyPending' 'if (result.kind === "customAction")'
qsw_assert_section_contains "$L" 'function activateAppsSearchResult' 'property string calculatorCopyPending' 'root.runCommand(result.command)'
qsw_assert_section_not_contains "$L" 'function activateAppsSearchResult' 'property string calculatorCopyPending' 'root.runCommand(searchField.text)'
echo 'Launcher built-in action aliases, descriptions and safe saved-action dispatch: OK'

#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
for token in 'rawQuery.startsWith(">")' 'rawQuery.slice(1).trim()' 'const customActionQuery = LauncherCustomActions.parseQuery(rawQuery)' 'customActionQuery.query, 0, true, fuzzyActionsEnabled' 'launcherQuery.startsWith(">") || launcherQuery.startsWith(":")' 'return "Search apps, @ filters, > commands or : saved actions..."' 'function buildLauncherActionResults(query, fuzzyActionsEnabled, fuzzySchemesEnabled, fuzzyWallpapersEnabled)' 'function launcherActionAliases(mode)' 'kind: "action"' 'targetMode: tab.mode' 'if (result.kind === "action")' 'model: root.appsUnifiedResults' 'root.buildCustomActionResults'; do qsw_assert_contains "$LAUNCHER" "$token" 'launcher action-prefix contract'; done
qsw_assert_section_not_contains "$LAUNCHER" 'function buildLauncherActionResults' 'function russianApplicationCount' 'buildCustomActionResults' 'action palette must not reuse custom-action parser'
for alias in apps run windows clipboard power network packages pass projects calculator; do qsw_assert_contains "$LAUNCHER" "\"$alias\"" "action alias $alias"; done
for token in 'searchField.text = ""' 'root.setMode(result.targetMode)' 'root.runCommand(result.command)'; do qsw_assert_section_contains "$LAUNCHER" 'function activateAppsSearchResult' 'property string calculatorCopyPending' "$token" 'action result activation'; done
printf 'Launcher > action prefix and Apps cross-search compatibility: OK\n'

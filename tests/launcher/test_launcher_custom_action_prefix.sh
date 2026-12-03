#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
README="$ROOT/README.md"
README_EN="$ROOT/README.en.md"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'const customActionQuery = LauncherCustomActions.parseQuery(rawQuery)' \
 'customActionQuery.query, 0, true, fuzzyActionsEnabled' \
 'launcherQuery.startsWith(">") || launcherQuery.startsWith(":")' \
 'if (result.kind === "customAction")' \
 'root.runCommand(result.command)' \
 'Search apps, @ filters, > commands or : saved actions...'; do
 qsw_assert_contains "$LAUNCHER" "$needle" "Launcher custom-action prefix: $needle"
done
qsw_assert_section_not_contains "$LAUNCHER" 'function buildLauncherActionResults' 'function russianApplicationCount' 'buildCustomActionResults' 'built-in > palette must stay separate from custom actions'
qsw_assert_contains "$README" 'каталог сохранённых пользовательских действий' 'Russian README documents dedicated custom-action prefix'
qsw_assert_contains "$README_EN" 'bare `:` lists all complete records' 'English README documents dedicated custom-action prefix'
qsw_assert_contains "$README_EN" 'palette stays dedicated to built-in navigation' 'English README documents built-in/custom separation'
echo 'Launcher custom-action prefix and built-in palette separation: OK'

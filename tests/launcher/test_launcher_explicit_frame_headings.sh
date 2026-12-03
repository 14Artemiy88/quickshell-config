#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsLauncherSection.qml"
while IFS='|' read -r heading guard control; do
    marker="heading: \"$heading\""
    qsw_assert_count "$SECTION" "$marker" 1 "one Launcher frame heading: $heading"
    qsw_assert_ancestor_object_contains "$SECTION" 'SettingsGroup {' "$marker" 'showFrame: true' "framed Launcher group: $heading"
    qsw_assert_ancestor_object_contains "$SECTION" 'SettingsGroup {' "$marker" 'visible:' "Launcher visibility binding: $heading"
    qsw_assert_ancestor_object_contains "$SECTION" 'SettingsGroup {' "$marker" "$guard" "Launcher tab guard: $heading"
    qsw_assert_ancestor_object_contains "$SECTION" 'SettingsGroup {' "$marker" "$control" "Launcher related control: $heading"
    qsw_assert_ancestor_object_not_contains "$SECTION" 'SettingsGroup {' "$marker" "text: \"$heading\"" "no duplicate Launcher title: $heading"
done <<'QSW_LAUNCHER_HEADINGS'
Поведение при открытии|root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 0|id: launcherDefaultModeCombo
Окно лаунчера|root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 2|targetProperty: "launcherRadius"
Элемент списка|root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 2|targetProperty: "launcherItemHeight"
Заголовок лаунчера|root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 2|id: launcherTitleTextField
Строка поиска|root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 2|targetProperty: "launcherSearchHeight"
Сквозной поиск|root.host && root.host.currentPageId === "launcher" && root.host.currentPageSubTabIndex === 3|launcherCrossSearchProjects
Проекты|root.host && root.host.currentPageId === "launcherProjects"|root.updateProject
QSW_LAUNCHER_HEADINGS
qsw_assert_delimiter_balance "$SECTION" 'Launcher settings QML delimiter balance'
printf 'Launcher explicit frame headings: OK (7 headings; controls and tab visibility retained)\n'

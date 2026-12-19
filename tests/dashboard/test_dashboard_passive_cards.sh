#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASH="$ROOT/components/Dashboard.qml"; DEFS="$ROOT/js/dashboard/DashboardCards.js"; SHELL="$ROOT/shell.qml"; README="$ROOT/README.md"
for forbidden in 'signal launcherRequested' 'signal calendarRequested' 'signal moduleSettingsRequested' 'settingsPageId' 'settingsRequested(string pageId)'; do qsw_assert_not_contains "$DASH" "$forbidden"; done
qsw_assert_not_contains "$DEFS" 'settingsPageId:'
qsw_assert_contains "$DASH" 'Accessible.role: Accessible.Grouping'
qsw_assert_contains "$DASH" 'details.push("Карточка предназначена для просмотра.'
qsw_assert_section_not_contains "$DASH" 'component InfoCard: Rectangle {' '// In Smart Editing, the fullscreen Dashboard surface' 'cardMouse'
qsw_assert_section_contains "$DASH" 'component InfoCard: Rectangle {' '// In Smart Editing, the fullscreen Dashboard surface' 'HoverHandler {'
qsw_assert_section_contains "$DASH" 'component InfoCard: Rectangle {' '// In Smart Editing, the fullscreen Dashboard surface' 'id: cardHover'
qsw_assert_contains "$DASH" 'mouse.accepted = true'
qsw_assert_not_contains "$SHELL" 'openDashboardModuleSettings'; qsw_assert_not_contains "$SHELL" 'onModuleSettingsRequested'
qsw_assert_contains "$SHELL" 'onSettingsRequested: shell.showSettings()'
qsw_assert_contains "$README" 'Карточки Dashboard информационные: клик по их поверхности ничего не открывает'
qsw_assert_contains "$README" 'кнопка общих настроек в правом верхнем углу'
qsw_assert_not_contains "$README" 'быстрые переходы к Launcher, календарю и Settings'
qsw_assert_not_contains "$README" 'Клик по всей карточке открывает настройки'
printf 'Dashboard passive information cards and explicit Settings navigation: PASS\n'

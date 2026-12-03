#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
NAV_CONTROLLER="$ROOT/components/settings/SettingsNavigationController.qml"
PAGE_HOST="$ROOT/components/settings/SettingsPageHost.qml"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
SEARCH="$ROOT/components/settings/SettingsSearchController.qml"
TAB="$ROOT/components/settings/primitives/SettingsTabBase.qml"

source "$ROOT/tests/lib/assertions.sh"
qsw_assert_section_contains "$NAV_CONTROLLER" 'function selectSettingsTab(' 'function ' 'root.currentPageId = pageId' 'Page selection updates stable page id'
qsw_assert_section_not_contains "$NAV_CONTROLLER" 'function selectSettingsTab(' 'function ' 'clearSettingsFocus' 'Page selection preserves invoking navigation focus'
qsw_assert_contains "$TAB" 'root.forceActiveFocus(Qt.MouseFocusReason)' 'Mouse activation focuses clicked navigation control'
qsw_assert_contains "$TAB" 'root.clicked()' 'Keyboard activation uses same routed control'
qsw_assert_contains "$PAGE_HOST" 'function resetScroll()' 'Page host exposes scroll reset helper'
qsw_assert_contains "$PAGE_HOST" 'otherFlick.contentY = 0' 'Page host resets scroll position'
qsw_assert_section_contains "$PAGE_HOST" 'onClicked: {' $'\n                        }' 'root.host.currentPageSubTabIndex = index' 'Subtab selection updates active index'
qsw_assert_section_not_contains "$PAGE_HOST" 'onClicked: {' $'\n                        }' 'clearSettingsFocus' 'Subtab transition preserves focus'
qsw_assert_section_contains "$PAGE_HOST" 'onClicked: {' $'\n                        }' 'root.resetScroll()' 'Subtab transition resets scroll'
qsw_assert_contains "$SEARCH" 'root.host.focusSettingsNavigationPage(pageId)' 'Search result navigation focuses destination'
qsw_assert_section_contains "$WIDGET" 'function openWeatherSettings()' 'function ' 'root.focusSettingsNavigationPage("weather")' 'Weather navigation restores sidebar focus'
qsw_assert_section_contains "$WIDGET" 'function openWeatherSettings()' 'function ' 'Qt.callLater' 'Weather navigation waits for destination visibility'
echo 'Settings focus restoration: page and subtab transitions retain invoking controls; search and programmatic routing focus their destination'

echo 'settings focus restore across page transitions: OK'

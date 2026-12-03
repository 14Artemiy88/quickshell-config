#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsDashboardSection.qml"
qsw_assert_contains "$SECTION" 'id: dashboardSettingsCardsRepeater' 'Dashboard settings cards Repeater exists'
qsw_assert_section_contains "$SECTION" 'delegate: Column {' $'\n            }\n        }' 'required property var modelData' 'Dashboard card delegate declares modelData'
qsw_assert_section_contains "$SECTION" 'delegate: Column {' $'\n            }\n        }' 'itemIndex: cardSettings.index' 'nested item index uses the Repeater delegate'
qsw_assert_section_contains "$SECTION" 'delegate: Column {' $'\n            }\n        }' 'required property int index' 'Dashboard delegate explicitly declares index'
qsw_assert_section_not_contains "$SECTION" 'delegate: Column {' $'\n            }\n        }' 'itemIndex: index' 'nested child does not read implicit index'
printf 'Dashboard drag-reorder index binding: OK\n'

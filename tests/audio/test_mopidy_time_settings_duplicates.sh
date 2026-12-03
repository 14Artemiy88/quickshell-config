#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
TIME="$ROOT/components/settings/sections/mopidy/SettingsMopidyTimeSection.qml"
WIDGET="$ROOT/components/settings/pages/SettingsMopidyPage.qml"

source "$ROOT/tests/lib/assertions.sh"
section="$TIME"
widget="$WIDGET"
qsw_assert_count "$section" 'targetProperty: "mopidyQueueDurationX"' 1 'Queue duration X editor'
qsw_assert_count "$section" 'targetProperty: "mopidyQueueDurationY"' 1 'Queue duration Y editor'
qsw_assert_count "$section" 'label: "Положение"' 1 'position-row label'
qsw_assert_not_contains "$section" 'text: "Положение X / Y"' 'obsolete position label'
qsw_assert_count "$widget" 'MopidySettings.SettingsMopidyTimeSection {' 1 'Mopidy time settings section instance'
qsw_assert_contains "$section" 'visible: host && host.currentPageId === "mopidy" && host.currentPageSubTabIndex === 1' 'Mopidy time section visibility'
qsw_assert_not_contains "$section" 'пример:  ·  /  —  /  |' 'obsolete separator example'
echo 'Mopidy time settings duplicate rows and separator helper: OK'

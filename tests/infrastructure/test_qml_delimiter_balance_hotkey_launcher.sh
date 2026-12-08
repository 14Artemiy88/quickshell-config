#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$ROOT/components/hotkeys/HotkeyManager.qml" 'HotkeyManager QML delimiter balance'
qsw_assert_delimiter_balance "$ROOT/components/settings/sections/SettingsHotkeysSection.qml" 'SettingsHotkeysSection QML delimiter balance'
qsw_assert_delimiter_balance "$ROOT/components/settings/sections/HotkeyActionRows.qml" 'HotkeyActionRows QML delimiter balance'
qsw_assert_delimiter_balance "$ROOT/components/settings/primitives/SettingsHotkeyEditor.qml" 'SettingsHotkeyEditor QML delimiter balance'
echo 'QML delimiter balance for HotkeyManager, SettingsHotkeyEditor and hotkey Settings components: OK'

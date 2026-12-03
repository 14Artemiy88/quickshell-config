#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
HOTKEYS="$ROOT/components/hotkeys/HotkeyManager.qml"
REGISTRY="$ROOT/js/hotkeys/HotkeyRegistry.js"
marker='// Apps: Enter/Return launches the currently selected'
end='root.mode === root.modeCalculator'
for needle in 'root.mode === root.modeApps' 'event.key === Qt.Key_Return' 'event.key === Qt.Key_Enter' 'root.launchCurrent()' 'event.accepted = true'; do
  qsw_assert_section_contains "$LAUNCHER" "$marker" "$end" "$needle" "Apps Enter/Return dispatch: $needle"
done
qsw_assert_section_before "$LAUNCHER" "$marker" "$end" 'root.launchCurrent()' 'event.accepted = true' 'Apps launch happens before event acceptance'
for needle in 'launcher.nix.openAddCommand' 'defaultSequence: "Ctrl+Enter"'; do qsw_assert_contains "$REGISTRY" "$needle" "Nix Add Command shortcut: $needle"; done
qsw_assert_contains "$HOTKEYS" 'launcherHost.openNixAddCommand()' 'Hotkey manager routes Nix Add Command'
qsw_assert_section_contains "$LAUNCHER" 'function launchCurrent()' 'function focusWindow' 'root.appsUnifiedResults[index]' 'launchCurrent resolves selected unified result'
qsw_assert_section_contains "$LAUNCHER" 'function launchCurrent()' 'function focusWindow' 'root.activateAppsSearchResult' 'launchCurrent routes Apps result'
qsw_assert_section_contains "$LAUNCHER" 'function launchEntry(entry)' 'function launchCurrent()' 'entry.execute()' 'launchEntry executes the selected entry'
qsw_assert_section_contains "$LAUNCHER" 'function launchEntry(entry)' 'function launchCurrent()' 'root.hideLauncher()' 'launchEntry hides Launcher after activation'
printf 'Launcher Apps Enter/Return activation: OK\n'

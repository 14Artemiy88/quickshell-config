#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/launcher/Launcher.qml"
fail() { printf 'Launcher async search race: FAIL: %s\n' "$1" >&2; exit 1; }

qsw_assert_contains "$QML" 'property int nixSearchGeneration: 0' 'Nix search generation is declared'
qsw_assert_section_contains "$QML" 'function hideLauncher()' 'function toggleLauncher()' 'root.nixSearchGeneration += 1' 'closing invalidates pending search'
qsw_assert_section_contains "$QML" 'function hideLauncher()' 'function toggleLauncher()' 'nixSearchTimer.stop()' 'closing stops search timer'
qsw_assert_section_contains "$QML" 'function hideLauncher()' 'function toggleLauncher()' 'nixSearchProcess.running = false' 'closing terminates search process'
qsw_assert_section_contains "$QML" 'function setMode(newMode)' 'function activeListForMode(' 'root.nixSearchGeneration += 1' 'changing mode invalidates pending search'
qsw_assert_section_contains "$QML" 'function setMode(newMode)' 'function activeListForMode(' 'nixSearchTimer.stop()' 'changing mode stops search timer'
for fragment in 'root.nixSearchGeneration += 1' 'nixSearchTimer.restart()'; do
  qsw_assert_section_contains "$QML" 'function scheduleNixSearch()' 'function nixSearchUrl(' "$fragment" "scheduleNixSearch: $fragment" || exit 1
done
for fragment in 'const requestGeneration = root.nixSearchGeneration' 'String(requestGeneration)' 'request_id=$2' '__SCHEMA__WILDCARD\\n__REQUEST__%s' '__SCHEMA__ERROR\\n__REQUEST__%s'; do
  qsw_assert_section_contains "$QML" 'function searchNixPackages()' 'function finishNixSearch(output)' "$fragment" "searchNixPackages: $fragment" || exit 1
done
for fragment in 'const requestMarker = "\n__REQUEST__"' 'requestMarkerIndex < 0' 'completedGeneration !== root.nixSearchGeneration' 'if (root.mode !== root.modeNix)'; do
  qsw_assert_section_contains "$QML" 'function finishNixSearch(output)' 'function addSelectedNixPackage(' "$fragment" "finishNixSearch: $fragment" || exit 1
done
qsw_assert_section_before "$QML" 'function finishNixSearch(output)' 'function addSelectedNixPackage(' 'completedGeneration !== root.nixSearchGeneration' 'root.nixResults = unique' 'stale response is rejected before results are committed'

response_is_current() {
  local output="$1" generation="$2" marker=$'\n__REQUEST__' returned
  [[ "$output" == *"$marker"* ]] || return 1
  returned="${output##*"$marker"}"
  returned="${returned//$'\n'/}"
  [[ "$returned" =~ ^[0-9]+$ ]] || return 1
  [[ "$returned" == "$generation" ]]
}
response_is_current $'{"hits":{}}\n__SCHEMA__WILDCARD\n__REQUEST__9' 9 || fail 'current generation response was rejected'
response_is_current $'{"hits":{}}\n__SCHEMA__WILDCARD\n__REQUEST__8' 9 && fail 'stale generation response was accepted'
response_is_current $'{"hits":{}}\n__SCHEMA__WILDCARD' 9 && fail 'response without request marker was accepted'
printf 'Launcher async Nix search ignores stale/out-of-order responses: OK\n'

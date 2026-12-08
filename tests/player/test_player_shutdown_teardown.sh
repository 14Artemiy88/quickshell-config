#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
FILE="$ROOT/components/Player.qml"
fail() { printf 'Player shutdown teardown: FAIL: %s\n' "$*" >&2; exit 1; }

[[ "$(grep -c 'property bool shuttingDown:' "$FILE")" -eq 1 ]] || fail 'shutdown state is missing or duplicated'
grep -Fq 'if (root.shuttingDown)' "$FILE" || fail 'poll scheduler does not reject work during shutdown'

block="$(sed -n '/Component.onDestruction:/,/^    Image {/p' "$FILE")"
[[ -n "$block" ]] || fail 'Component.onDestruction handler is missing'
for token in \
    'root.shuttingDown = true' \
    'root.playerPollGeneration += 1' \
    'root.dashboardPollGeneration += 1' \
    'root.playerPollPending = false' \
    'root.dashboardPollPending = false' \
    'if (proc.running)' \
    'proc.running = false' \
    'if (dashboardPlayersProc.running)' \
    'dashboardPlayersProc.running = false'; do
    grep -Fq "$token" <<< "$block" || fail "teardown is missing: $token"
done

for token in \
    'running: !root.shuttingDown && Settings.loaded && Settings.player' \
    'running: !root.shuttingDown && Settings.loaded && Settings.player && root.dashboardMediaActive' \
    'if (root.shuttingDown) {'; do
    grep -Fq "$token" "$FILE" || fail "poll cancellation guard is missing: $token"
done

printf 'Player shutdown teardown: polling processes cancelled and late scheduling blocked: PASS\n'

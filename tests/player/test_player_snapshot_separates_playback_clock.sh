#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
PLAYER="$ROOT/components/Player.qml"
DASHBOARD="$ROOT/components/Dashboard.qml"

for token in \
    'property string playerPosition: ""' \
    'property string playerDuration: ""' \
    'property string playerTimeleft: ""' \
    'readonly property var currentPlayerSnapshot:' \
    'function playerPresentationMatches(previous, next)' \
    'if (!root.playerPresentationMatches(root.player, data))' \
    'root.playerPosition = data.position' \
    'root.playerDuration = data.duration' \
    'root.playerTimeleft = data.timeleft'; do
    qsw_assert_contains "$PLAYER" "$token" "Player snapshot split: $token"
done

presentation_function="$(sed -n '/function playerPresentationMatches(/,/^    }/p' "$PLAYER")"
for dynamic in position duration timeleft; do
    if grep -Fq "\"$dynamic\"" <<< "$presentation_function"; then
        echo "Player snapshot split: $dynamic must not invalidate static presentation" >&2
        exit 1
    fi
done

accept_function="$(sed -n '/function acceptPlayerSnapshot(/,/^    }/p' "$PLAYER")"
[[ "$(grep -Fc 'root.player =' <<< "$accept_function")" -eq 1 ]] || {
    echo 'Player snapshot split: presentation object must have one guarded assignment' >&2
    exit 1
}
grep -Fq 'if (!root.playerPresentationMatches(root.player, data))' <<< "$accept_function" || {
    echo 'Player snapshot split: presentation assignment is not guarded by a field comparison' >&2
    exit 1
}

for token in \
    'text: root.playerTimeleft || ""' \
    'Number(root.playerPosition || 0)' \
    'Number(root.playerDuration || 0)' \
    'function onPlayerPositionChanged() { root.validatePendingSeek() }'; do
    qsw_assert_contains "$PLAYER" "$token" "Player playback clock: $token"
done
qsw_assert_not_contains "$PLAYER" 'root.player.position'
qsw_assert_not_contains "$PLAYER" 'root.player.duration'
qsw_assert_not_contains "$PLAYER" 'root.player.timeleft'

qsw_assert_contains "$PLAYER" 'if (!root.dashboardMediaActive)' 'Live fallback snapshots are gated while Dashboard Media is inactive'
qsw_assert_contains "$PLAYER" 'return source' 'Inactive Dashboard reuses the stable presentation object'
qsw_assert_contains "$DASHBOARD" 'source.currentPlayerSnapshot' 'Dashboard uses the complete live fallback snapshot'
qsw_assert_contains "$DASHBOARD" 'selected !== source.player' 'Dashboard prefers its independently polled backend snapshot'

printf 'Player snapshot presentation/playback split: OK\n'

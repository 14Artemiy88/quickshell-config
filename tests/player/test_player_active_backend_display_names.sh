#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/scripts/player.d/common.sh"

check_name() {
    local backend="$1" expected="$2" actual
    actual="$(player_backend_display_name "$backend")"
    [[ "$actual" == "$expected" ]] || {
        printf 'Backend %s display name mismatch: expected <%s>, got <%s>\n' "$backend" "$expected" "$actual" >&2
        exit 1
    }
}

check_name deadbeef 'DeaDBeeF'
check_name mopidy 'Mopidy'
check_name mpv 'mpv'
check_name spotify 'Spotify'
check_name plasma-browser-integration 'Браузер'
check_name org.telegram.desktop 'Telegram'
check_name custom-backend 'custom-backend'
printf 'Active Player backend display names: OK\n'

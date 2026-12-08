#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

qsw_assert_contains "$ROOT/scripts/system_monitor" 'STATE_NET="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/desktop-shell-net"' \
    'network counter baseline stays in XDG_RUNTIME_DIR'
qsw_assert_contains "$ROOT/scripts/system_monitor" 'CACHE_NET="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/desktop-shell-net_cache"' \
    'network connection cache stays in XDG_RUNTIME_DIR'
qsw_assert_contains "$ROOT/scripts/system_monitor.d/top_apps.sh" 'local runtime_dir="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}"' \
    'Top Apps snapshot stays in a runtime/temp directory'
qsw_assert_contains "$ROOT/scripts/player.d/common.sh" 'declare -r IMG_PATH="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/desktop-shell-player"' \
    'Player artwork and snapshots stay in XDG_RUNTIME_DIR'
qsw_assert_contains "$ROOT/js/settings/SettingsPersistence.js" 'if (writerBusy(owner.writer)) {' \
    'settings writes are serialized'
qsw_assert_contains "$ROOT/js/settings/SettingsPersistence.js" 'owner.pendingWriteRequested = true' \
    'settings save requests coalesce while the writer is busy'
qsw_assert_contains "$ROOT/scripts/calendar_notes" 'mv -f -- "$tmp" "$FILE"' \
    'calendar note edits publish atomically'

printf 'Runtime state write paths: OK\n'

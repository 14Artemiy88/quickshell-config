#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
export HOME="$work/home"
export XDG_CONFIG_HOME="$HOME/config" XDG_DATA_HOME="$HOME/share" XDG_STATE_HOME="$HOME/state" XDG_CACHE_HOME="$HOME/cache"
export XDG_RUNTIME_DIR="$work/runtime"
mkdir -p "$HOME" "$XDG_RUNTIME_DIR" "$work/bin"
source "$ROOT/scripts/env"
source "$ROOT/scripts/timer.d/common.sh"
source "$ROOT/scripts/timer.d/schedule.sh"
fail() { printf 'Timer schedule snapshot fast path: FAIL: %s\n' "$1" >&2; exit 1; }

real_jq="$(command -v jq)"
real_readlink="$(command -v readlink)"
real_cksum="$(command -v cksum)"
export TIMER_TEST_REAL_JQ="$real_jq" TIMER_TEST_REAL_READLINK="$real_readlink" TIMER_TEST_REAL_CKSUM="$real_cksum"
export TIMER_TEST_JQ_LOG="$work/jq.log" TIMER_TEST_TZ_LOOKUP_LOG="$work/tz-lookup.log"
cat > "$work/bin/jq" <<'WRAPPER'
#!/bin/sh
printf '%s\n' "$*" >> "$TIMER_TEST_JQ_LOG"
exec "$TIMER_TEST_REAL_JQ" "$@"
WRAPPER
cat > "$work/bin/readlink" <<'WRAPPER'
#!/bin/sh
printf 'readlink\n' >> "$TIMER_TEST_TZ_LOOKUP_LOG"
exec "$TIMER_TEST_REAL_READLINK" "$@"
WRAPPER
cat > "$work/bin/cksum" <<'WRAPPER'
#!/bin/sh
printf 'cksum\n' >> "$TIMER_TEST_TZ_LOOKUP_LOG"
exec "$TIMER_TEST_REAL_CKSUM" "$@"
WRAPPER
chmod +x "$work/bin/jq" "$work/bin/readlink" "$work/bin/cksum"
PATH="$work/bin:$PATH"
export PATH
unset TZ || true

TIMER_SCHEDULE_FILE="$QS_DATA_DIR/timer-schedule.json"
TIMER_SCHEDULE_LOCK="$QS_STATE_DIR/timer-schedule.lock"
now=1900000000

timer_schedule_ensure_file >/dev/null || fail 'could not initialize schedule store'

# An empty schedule should need only the file-schema check and one enabled-event
# snapshot. It must not resolve the local timezone or scan the store a second time.
: > "$TIMER_TEST_JQ_LOG"
: > "$TIMER_TEST_TZ_LOOKUP_LOG"
timer_schedule_tick "$now" || fail 'empty schedule tick failed'
[[ "$(wc -l < "$TIMER_TEST_JQ_LOG")" -eq 1 ]] || fail 'empty schedule did not use exactly one enabled-event snapshot'
[[ ! -s "$TIMER_TEST_TZ_LOOKUP_LOG" ]] || fail 'empty schedule performed an unnecessary timezone lookup'
[[ "$(grep -Fc '.events[]? | select((.enabled | tostring) == "true")' "$TIMER_TEST_JQ_LOG" || true)" -eq 1 ]] || fail 'empty schedule did not use one enabled-event query'

# Disabled entries remain visible in the persisted schedule but need neither
# timezone reconciliation nor a second event scan until enabled again.
printf '%s\n' '{"version":1,"events":[{"id":"disabled","enabled":false,"kind":"once","date":"2099-01-01","time":"10:00","duration":30,"message":"paused","nextRun":4070908800,"localTimezone":"UTC"}]}' > "$TIMER_SCHEDULE_FILE"
: > "$TIMER_TEST_JQ_LOG"
: > "$TIMER_TEST_TZ_LOOKUP_LOG"
timer_schedule_tick "$now" || fail 'disabled-only schedule tick failed'
[[ "$(wc -l < "$TIMER_TEST_JQ_LOG")" -eq 1 ]] || fail 'disabled-only schedule did not use exactly one enabled-event snapshot'
[[ ! -s "$TIMER_TEST_TZ_LOOKUP_LOG" ]] || fail 'disabled-only schedule performed an unnecessary timezone lookup'
[[ "$(jq -r '.events[0].enabled' "$TIMER_SCHEDULE_FILE")" == false ]] || fail 'disabled schedule entry changed during idle tick'

# Stable enabled events share one snapshot across timezone reconciliation and
# due checks. The current timezone is captured before installing the wrappers.
current_timezone="$(timer_schedule_local_timezone)" || fail 'could not resolve current timezone for fixture'
jq -n --arg timezone "$current_timezone" \
    '{version:1,events:[{id:"future",enabled:true,kind:"once",date:"2099-01-01",time:"10:00",duration:30,message:"future",nextRun:4070908800,localTimezone:$timezone}]}' \
    > "$TIMER_SCHEDULE_FILE"
: > "$TIMER_TEST_JQ_LOG"
: > "$TIMER_TEST_TZ_LOOKUP_LOG"
timer_schedule_tick "$now" || fail 'stable enabled schedule tick failed'
[[ "$(grep -Fc '.events[]? | select((.enabled | tostring) == "true")' "$TIMER_TEST_JQ_LOG" || true)" -eq 1 ]] || fail 'stable schedule did not reuse one enabled-event snapshot'
[[ "$(jq -r '.events[0].nextRun' "$TIMER_SCHEDULE_FILE")" == 4070908800 ]] || fail 'stable future occurrence was unexpectedly changed'

# A timezone change mutates localTimezone/nextRun. The daemon must reload the
# enabled snapshot after reconciliation so due checks use the updated record.
TZ=Europe/Berlin jq -n \
    '{version:1,events:[{id:"weekly-zone",enabled:true,kind:"weekly",weekdays:[1,2,3,4,5,6,7],time:"10:00",duration:30,message:"zone-change",nextRun:4070908800,localTimezone:"UTC"}]}' \
    > "$TIMER_SCHEDULE_FILE"
: > "$TIMER_TEST_JQ_LOG"
TZ=Europe/Berlin timer_schedule_tick "$now" || fail 'timezone-change schedule tick failed'
[[ "$(jq -r '.events[0].localTimezone' "$TIMER_SCHEDULE_FILE")" == Europe/Berlin ]] || fail 'timezone change was not reconciled'
[[ "$(grep -Fc '.events[]? | select((.enabled | tostring) == "true")' "$TIMER_TEST_JQ_LOG" || true)" -eq 2 ]] || fail 'timezone change did not reload the enabled snapshot exactly once'

printf 'Timer schedule snapshot fast path: empty/disabled schedules skip timezone work; active schedules reuse one snapshot; timezone changes reload safely\n'

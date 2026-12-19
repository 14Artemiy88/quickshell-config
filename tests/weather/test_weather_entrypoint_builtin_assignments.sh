#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$ROOT/scripts/weather"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/config" "$TMP/data" "$TMP/state" "$TMP/cache/weather" "$TMP/home"
printf '%s\n' '{"weatherToken":"test-token"}' > "$TMP/config/settings.json"
: > "$TMP/config/.migration-settings-v1"
: > "$TMP/data/.migration-calendar-notes-v1"
export HOME="$TMP/home" QS_PROJECT_DIR="$ROOT" QS_CONFIG_DIR="$TMP/config"
export QS_DATA_DIR="$TMP/data" QS_STATE_DIR="$TMP/state" QS_CACHE_DIR="$TMP/cache"
export WEATHER_CACHE_TTL=600

# A warm cache for each supported endpoint proves the inline key assembly
# preserves the exact established filenames, including the empty-param key.
printf '%s\n' '{"temperature":19,"summary":"now"}' > "$TMP/cache/weather/now_.json"
printf '%s\n' '[{"temperature":20,"summary":"day"}]' > "$TMP/cache/weather/day__days_2.json"
printf '%s\n' '[{"temperature":21,"summary":"week"}]' > "$TMP/cache/weather/week__days_5.json"
for key in now day week; do touch "$TMP/cache/weather/${key}"*.json; done
[[ "$("$SCRIPT" now)" == '{"temperature":19,"summary":"now"}' ]]
[[ "$("$SCRIPT" day)" == '[{"temperature":20,"summary":"day"}]' ]]
[[ "$("$SCRIPT" week)" == '[{"temperature":21,"summary":"week"}]' ]]

source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/scripts/weather"
[[ -f "$source_file" ]] || source_file="$ROOT/scripts/weather/weather"
qsw_assert_not_contains "$source_file" 'cache_file=$(weather_cache_file "$cache_name" "$params")' 'cache path command substitution'
qsw_assert_not_contains "$source_file" '"$([[ "${2:-}" == "--force" ]] && echo true || echo false)"' 'force flag subshell'
qsw_assert_contains "$source_file" $'force=false\nprovider=\"gismeteo\"' 'weather CLI parser defaults to the existing provider without a command-substitution subshell'
qsw_assert_contains "$source_file" '--force)' 'force flag is parsed without a command-substitution subshell'
qsw_assert_contains "$source_file" '--provider)' 'provider selector is parsed without a command-substitution subshell'
qsw_assert_contains "$source_file" 'cache_file="$WEATHER_CACHE_DIR/${cache_name}_${params//[^a-zA-Z0-9]/_}.json"' 'inline cache key sanitization'
echo 'Weather entrypoint built-in assignments: key/force parsing avoid command-substitution subshells'

if ! grep -q 'test_weather_entrypoint_builtin_assignments.sh' "$ROOT/CHECK.sh"; then
    echo 'Weather entrypoint built-in assignments test is not registered in CHECK.sh' >&2
    exit 1
fi
echo 'Weather entrypoint cache-key compatibility and forced-flag regression test: OK'

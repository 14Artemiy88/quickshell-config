#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fail() { printf 'System monitor Volumes collector profiling: FAIL: %s\n' "$*" >&2; exit 1; }
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT

cat > "$TMP/pactl" <<'MOCK_PACTL'
#!/usr/bin/env bash
set -euo pipefail
[[ "${1:-}" == list && "${2:-}" == sink-inputs ]] || exit 2
printf 'call\n' >> "$PACTL_CALL_LOG"
printf '%s' "${XDG_RUNTIME_DIR:-<unset>}" > "$PACTL_XDG_LOG"
cat "$PACTL_FIXTURE"
MOCK_PACTL
chmod +x "$TMP/pactl"
cat > "$TMP/pactl-output.txt" <<'FIXTURE'
Sink Input #42
    Properties:
        media.name = "Browser \\"Music\\" \\\\ Stream"
    Volume: front-left: 65536 / 100% / 0.00 dB
Sink Input #87
    Properties:
        media.name = "Video Player"
    Volume: front-left: 32768 / 50% / -18.06 dB
FIXTURE
export PATH="$TMP:$PATH"
export PACTL_CALL_LOG="$TMP/pactl-calls.log"
export PACTL_XDG_LOG="$TMP/pactl-xdg.log"
export PACTL_FIXTURE="$TMP/pactl-output.txt"
export XDG_RUNTIME_DIR="$TMP/original-runtime"
mkdir -p "$XDG_RUNTIME_DIR"

source "$ROOT/scripts/system_monitor.d/volumes.sh"
PROFILE="$TMP/direct-profile.tsv"
: > "$PROFILE"
unset VOLUME_COLLECTOR_PROFILE_FILE VOLUME_COLLECTOR_PROFILE_RUN_ID VOLUME_COLLECTOR_PROFILE_KIND || true
plain="$(get_volumes)"
[[ ! -s "$PROFILE" ]] || fail 'collector wrote profile events without opt-in'
printf '%s\n' "$plain" | jq -e 'length == 2 and .[0].num == "42" and .[0].value == "100" and .[1].num == "87" and .[1].name == "Video Player"' >/dev/null || fail "plain volume JSON changed: $plain"

export VOLUME_COLLECTOR_PROFILE_FILE="$PROFILE"
export VOLUME_COLLECTOR_PROFILE_RUN_ID=direct-1
export VOLUME_COLLECTOR_PROFILE_KIND=volumes
profiled="$(get_volumes)"
[[ "$profiled" == "$plain" ]] || fail 'profiling changed the collector JSON payload'
grep -q $'^direct-1\tvolumes\texec_pactl\t1$' "$PROFILE" || fail 'pactl launch was not counted'
grep -q $'^direct-1\tvolumes\texec_awk\t1$' "$PROFILE" || fail 'AWK launch was not counted'
grep -q $'^direct-1\tvolumes\tvolume_sink_inputs\t2$' "$PROFILE" || fail 'parsed sink input count is incorrect'
grep -q $'^direct-1\tvolumes\tvolume_json_awk_encode\t1$' "$PROFILE" || fail 'production AWK encoder event was not counted'
if [[ "${EPOCHREALTIME:-}" =~ ^[0-9]+\.[0-9]+$ ]]; then
    grep -Eq $'^direct-1\tvolumes\tvolume_parse_and_encode_us\t[0-9]+$' "$PROFILE" || fail 'combined production parse/encode timing is missing with EPOCHREALTIME'
fi

: > "$PROFILE"
export VOLUME_COLLECTOR_PROFILE_RUN_ID=direct-bash
bash_profiled="$(VOLUME_JSON_ENCODER=bash get_volumes)"
[[ "$bash_profiled" == "$plain" ]] || fail 'Bash rollback encoder changed the profiling payload'
grep -q $'^direct-bash\tvolumes\texec_pactl\t1$' "$PROFILE" || fail 'Bash rollback pactl launch was not counted'
grep -q $'^direct-bash\tvolumes\texec_awk\t1$' "$PROFILE" || fail 'Bash rollback parser launch was not counted'
grep -q $'^direct-bash\tvolumes\tvolume_sink_inputs\t2$' "$PROFILE" || fail 'Bash rollback parsed sink input count is incorrect'
if [[ "${EPOCHREALTIME:-}" =~ ^[0-9]+\.[0-9]+$ ]]; then
    grep -Eq $'^direct-bash\tvolumes\tvolume_parse_and_read_us\t[0-9]+$' "$PROFILE" || fail 'Bash rollback parse/read timing is missing with EPOCHREALTIME'
    grep -Eq $'^direct-bash\tvolumes\tvolume_json_encode_us\t[0-9]+$' "$PROFILE" || fail 'Bash rollback JSON encoding timing is missing with EPOCHREALTIME'
fi
[[ "$(cat "$PACTL_XDG_LOG")" == "$XDG_RUNTIME_DIR" ]] || fail 'collector changed XDG_RUNTIME_DIR'

# Saved profile + overrides must be reported with the same precedence as the
# System Monitor benchmark; the per-volume tool remains read-only.
cat > "$TMP/settings.json" <<'SETTINGS'
{
  "settingsPersistenceFormat": "profile-overrides-v1",
  "activeProfile": "work",
  "profiles": {
    "work": {
      "systemMonitorInterval": 1500,
      "modules": {
        "topAppsCpu": true,
        "topAppsRam": false,
        "networkStat": true,
        "volumes": true,
        "networks": false
      }
    }
  },
  "profileOverrides": {
    "systemMonitorInterval": 750,
    "modules": { "topAppsCpu": false, "volumes": false, "networks": true }
  }
}
SETTINGS
cp "$TMP/settings.json" "$TMP/settings.before.json"
: > "$PACTL_CALL_LOG"
VOLUME_COLLECTOR_PROFILE_FORCE_DATE=1 \
VOLUME_COLLECTOR_PROFILE_RUNS=1 \
VOLUME_COLLECTOR_PROFILE_WARMUPS=0 \
SYSTEM_MONITOR_BENCH_SETTINGS_FILE="$TMP/settings.json" \
    "$ROOT/scripts/diagnostics/profile-volume-collector" > "$TMP/profile-report.txt"
grep -q 'GNU date +%s%N fallback (whole-call timings only)' "$TMP/profile-report.txt" || fail 'date fallback clock was not selected'
grep -q 'internal stage timings are omitted' "$TMP/profile-report.txt" || fail 'fallback mode did not omit internal stages'
grep -q 'Configured polling interval: 750 ms' "$TMP/profile-report.txt" || fail 'profile override polling interval was not applied'
grep -q 'Top Apps CPU=0, Top Apps RAM=0, Network Stat=1, Volumes=0, Networks=1' "$TMP/profile-report.txt" || fail 'effective collector switches were not merged correctly'
grep -q 'Volumes is disabled in the saved profile; its isolated timing is diagnostic only' "$TMP/profile-report.txt" || fail 'disabled Volumes notice missing'
grep -q 'Diagnostic clock launches' "$TMP/profile-report.txt" || fail 'fallback date launch count missing'
grep -q '^JSON encoder: awk$' "$TMP/profile-report.txt" || fail 'production AWK encoder is not reported as default'
grep -q 'inline AWK JSON encoder 1.00 per poll' "$TMP/profile-report.txt" || fail 'production AWK encoder event missing from default profile report'
VOLUME_JSON_ENCODER=bash \
VOLUME_COLLECTOR_PROFILE_RUNS=1 \
VOLUME_COLLECTOR_PROFILE_WARMUPS=0 \
SYSTEM_MONITOR_BENCH_SETTINGS_FILE="$TMP/settings.json" \
    "$ROOT/scripts/diagnostics/profile-volume-collector" > "$TMP/profile-bash-report.txt"
grep -q '^JSON encoder: bash$' "$TMP/profile-bash-report.txt" || fail 'profile CLI did not report the Bash rollback encoder'
if grep -q 'inline AWK JSON encoder' "$TMP/profile-bash-report.txt"; then fail 'Bash rollback incorrectly reported the AWK encoder'; fi
[[ "$(cat "$PACTL_XDG_LOG")" == "$XDG_RUNTIME_DIR" ]] || fail 'profiler changed XDG_RUNTIME_DIR/session runtime'
cmp -s "$TMP/settings.json" "$TMP/settings.before.json" || fail 'profiler modified saved settings'

printf 'System monitor Volumes profiling opt-in, output equivalence, command counts, configured overrides and D-Bus runtime preservation: OK\n'

#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf -- "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/bin" "$TMP_DIR/runtime" "$TMP_DIR/config" "$TMP_DIR/data" "$TMP_DIR/state" "$TMP_DIR/cache"
export XDG_RUNTIME_DIR="$TMP_DIR/runtime"
export XDG_CONFIG_HOME="$TMP_DIR/config"
export XDG_DATA_HOME="$TMP_DIR/data"
export XDG_STATE_HOME="$TMP_DIR/state"
export XDG_CACHE_HOME="$TMP_DIR/cache"
export MPV_AGE_STAT_LOG="$TMP_DIR/stat.log"
export MPV_AGE_DATE_LOG="$TMP_DIR/date.log"
export MPV_AGE_CAPTURE_LOG="$TMP_DIR/capture.log"
export PATH="$TMP_DIR/bin:$PATH"
: > "$MPV_AGE_STAT_LOG"
: > "$MPV_AGE_DATE_LOG"
: > "$MPV_AGE_CAPTURE_LOG"

cat > "$TMP_DIR/bin/stat" <<'STUB'
#!/usr/bin/env bash
printf 'stat\n' >> "$MPV_AGE_STAT_LOG"
exec /usr/bin/stat "$@"
STUB
cat > "$TMP_DIR/bin/date" <<'STUB'
#!/usr/bin/env bash
printf 'date\n' >> "$MPV_AGE_DATE_LOG"
exec /usr/bin/date "$@"
STUB
chmod +x "$TMP_DIR/bin/stat" "$TMP_DIR/bin/date"

source "$ROOT/scripts/player.d/common.sh"
printf -v now '%(%s)T' -1
[[ "$now" =~ ^[0-9]{10,12}$ ]] || { echo 'could not obtain epoch from Bash builtin' >&2; exit 1; }

source_path='/media/Performance test.mp4'
mpv_snapshot_key_into "$source_path" key
snapshot_name="mpv-${key}-${now}123456789.png"
snapshot_path="$IMG_PATH/$snapshot_name"
mkdir -p "$IMG_PATH"
printf 'valid snapshot\n' > "$snapshot_path"
mpv_store_latest_snapshot_for_key "$key" "$snapshot_name" "$now"

# A normal warm-cache Player poll reads the publication epoch from the atomic
# sidecar and uses Bash's clock builtin; it must not launch stat or date.
: > "$MPV_AGE_STAT_LOG"
: > "$MPV_AGE_DATE_LOG"
hit="$(get_mpv_snapshot "$source_path" '12.5' false 60)"
[[ "$hit" == "$snapshot_path" ]] || { echo 'warm snapshot cache hit changed the selected frame' >&2; exit 1; }
[[ ! -s "$MPV_AGE_STAT_LOG" ]] || { echo 'warm snapshot cache hit launched stat' >&2; exit 1; }
[[ ! -s "$MPV_AGE_DATE_LOG" ]] || { echo 'warm snapshot cache hit launched date' >&2; exit 1; }

# Pre-v2099 sidecars contain only the filename. Upgrade them with one mtime
# lookup, then prove the following poll is fully builtin-only.
printf '%s\n' "$snapshot_name" > "$IMG_PATH/.mpv-${key}.latest"
: > "$MPV_AGE_STAT_LOG"
: > "$MPV_AGE_DATE_LOG"
hit="$(get_mpv_snapshot "$source_path" '13' false 60)"
[[ "$hit" == "$snapshot_path" ]] || { echo 'legacy sidecar migration lost a fresh frame' >&2; exit 1; }
[[ "$(wc -l < "$MPV_AGE_STAT_LOG")" -eq 1 ]] || { echo 'legacy sidecar was not upgraded with exactly one stat lookup' >&2; exit 1; }
[[ ! -s "$MPV_AGE_DATE_LOG" ]] || { echo 'legacy sidecar migration launched date unnecessarily' >&2; exit 1; }
{
    IFS= read -r sidecar_name || true
    IFS= read -r sidecar_epoch || true
} < "$IMG_PATH/.mpv-${key}.latest"
[[ "$sidecar_name" == "$snapshot_name" && "$sidecar_epoch" =~ ^[0-9]+$ ]] || {
    echo 'legacy sidecar did not gain a valid cached timestamp' >&2; exit 1;
}
: > "$MPV_AGE_STAT_LOG"
hit="$(get_mpv_snapshot "$source_path" '13.5' false 60)"
[[ "$hit" == "$snapshot_path" && ! -s "$MPV_AGE_STAT_LOG" ]] || {
    echo 'upgraded sidecar still launches stat on a warm poll' >&2; exit 1;
}

# An expired cached timestamp still triggers exactly one capture attempt.
expired_epoch=$((now - 120))
mpv_store_latest_snapshot_for_key "$key" "$snapshot_name" "$expired_epoch"
MOCK_CAPTURE_PATH="$TMP_DIR/refreshed.png"
printf 'refreshed snapshot\n' > "$MOCK_CAPTURE_PATH"
create_mpv_snapshot() {
    printf 'capture\n' >> "$MPV_AGE_CAPTURE_LOG"
    printf '%s\n' "$MOCK_CAPTURE_PATH"
}
: > "$MPV_AGE_CAPTURE_LOG"
: > "$MPV_AGE_STAT_LOG"
: > "$MPV_AGE_DATE_LOG"
refreshed="$(get_mpv_snapshot "$source_path" '14' false 60)"
[[ "$refreshed" == "$MOCK_CAPTURE_PATH" ]] || { echo 'expired snapshot did not use the refreshed frame' >&2; exit 1; }
[[ "$(wc -l < "$MPV_AGE_CAPTURE_LOG")" -eq 1 ]] || { echo 'expired snapshot did not trigger exactly one capture' >&2; exit 1; }
[[ ! -s "$MPV_AGE_STAT_LOG" && ! -s "$MPV_AGE_DATE_LOG" ]] || {
    echo 'cached publication timestamp fallback launched a subprocess for an expired snapshot' >&2; exit 1;
}

# Failed-frame attempt markers already contain their epoch. A recent marker
# must suppress another ffmpeg attempt without stat/date processes.
bad_source='/media/Unsupported live stream.mkv'
mpv_snapshot_key_into "$bad_source" bad_key
mpv_store_latest_snapshot_for_key "$bad_key" ''
printf '%s\n' "$now" > "$IMG_PATH/.mpv-${bad_key}.attempt"
: > "$MPV_AGE_CAPTURE_LOG"
: > "$MPV_AGE_STAT_LOG"
: > "$MPV_AGE_DATE_LOG"
bad_result=''
get_mpv_snapshot "$bad_source" '1' false 60 > "$TMP_DIR/bad.out" || true
bad_result="$(<"$TMP_DIR/bad.out")"
[[ -z "$bad_result" && ! -s "$MPV_AGE_CAPTURE_LOG" ]] || { echo 'recent failure marker did not suppress a new capture' >&2; exit 1; }
[[ ! -s "$MPV_AGE_STAT_LOG" && ! -s "$MPV_AGE_DATE_LOG" ]] || {
    echo 'recent failure marker launched stat/date instead of using its stored epoch' >&2; exit 1;
}

# Malformed attempt markers retain the old mtime fallback rather than being
# trusted as valid timestamps.
printf 'not-an-epoch\n' > "$IMG_PATH/.mpv-${bad_key}.attempt"
: > "$MPV_AGE_STAT_LOG"
get_mpv_snapshot "$bad_source" '1' false 60 > "$TMP_DIR/bad-malformed.out" || true
[[ "$(wc -l < "$MPV_AGE_STAT_LOG")" -eq 1 ]] || {
    echo 'malformed attempt marker did not use the mtime compatibility fallback' >&2; exit 1;
}

printf 'mpv snapshot age fast path: warm cache and failure throttle avoid stat/date; legacy and malformed markers migrate safely: OK\n'

#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/bin" "$TMP_DIR/cache" "$TMP_DIR/runtime" "$TMP_DIR/config" "$TMP_DIR/data" "$TMP_DIR/state" "$TMP_DIR/home"
export HOME="$TMP_DIR/home" XDG_CACHE_HOME="$TMP_DIR/cache" XDG_RUNTIME_DIR="$TMP_DIR/runtime"
export XDG_CONFIG_HOME="$TMP_DIR/config" XDG_DATA_HOME="$TMP_DIR/data" XDG_STATE_HOME="$TMP_DIR/state"
export QS_PROJECT_DIR="$ROOT" AWK_CALL_LOG="$TMP_DIR/awk-calls"
mkdir -p "$HOME" "$XDG_CACHE_HOME/quickshell-widgets/mopidy-covers"

cat > "$TMP_DIR/bin/awk" <<'STUB'
#!/usr/bin/env bash
printf 'awk\n' >> "$AWK_CALL_LOG"
exit 97
STUB
cat > "$TMP_DIR/bin/file" <<'STUB'
#!/usr/bin/env bash
printf 'image/png\n'
STUB
chmod +x "$TMP_DIR/bin/awk" "$TMP_DIR/bin/file"
export PATH="$TMP_DIR/bin:$PATH"

track_uri='http://music.test/track id?source=library'
cover="$TMP_DIR/cover.png"
printf 'mock cover bytes\n' > "$cover"
# Seed the existing cache entry using the unchanged digest input format.
hash_output="$(printf '%s' "$track_uri" | sha256sum)"
key="${hash_output%% *}"
printf 'file://%s\n' "$cover" > "$XDG_CACHE_HOME/quickshell-widgets/mopidy-covers/$key.uri"

result="$(bash -c '
  set -euo pipefail
  source "$QS_PROJECT_DIR/scripts/player.d/common.sh"
  source "$QS_PROJECT_DIR/scripts/mopidy/player_backend.sh"
  mopidy_cover_for_track "$1"
' _ "$track_uri")"
[[ "$result" == "$cover" ]] || { echo "Mopidy cover key parse: unexpected result: $result" >&2; exit 1; }
[[ ! -s "$AWK_CALL_LOG" ]] || { echo "Mopidy cover cache key still launched awk" >&2; exit 1; }

local_path="$(bash -c '
  set -euo pipefail
  source "$QS_PROJECT_DIR/scripts/mopidy/player_backend.sh"
  mopidy_local_track_path "file:///tmp/Artist%20Name/track%2Eflac"
')"
[[ "$local_path" == '/tmp/Artist Name/track.flac' ]] || { echo "Local file URI decoding changed: $local_path" >&2; exit 1; }
localhost_path="$(bash -c '
  set -euo pipefail
  source "$QS_PROJECT_DIR/scripts/mopidy/player_backend.sh"
  mopidy_local_track_path "file://localhost/tmp/Artist%20Name/track.flac"
')"
[[ "$localhost_path" == '/tmp/Artist Name/track.flac' ]] || { echo "Localhost file URI decoding changed: $localhost_path" >&2; exit 1; }
uppercase_path="$(bash -c '
  set -euo pipefail
  source "$QS_PROJECT_DIR/scripts/mopidy/player_backend.sh"
  mopidy_local_track_path "FILE:///tmp/Artist%20Name/track.flac"
')"
[[ "$uppercase_path" == '/tmp/Artist Name/track.flac' ]] || { echo "Uppercase file scheme decoding changed: $uppercase_path" >&2; exit 1; }
remote_path="$(bash -c '
  set -euo pipefail
  source "$QS_PROJECT_DIR/scripts/mopidy/player_backend.sh"
  mopidy_local_track_path "file://remote-host/tmp/track.flac"
')"
[[ -z "$remote_path" ]] || { echo "Remote-host file URI should not be treated as local: $remote_path" >&2; exit 1; }
if grep -Eq 'python3?' "$ROOT/scripts/mopidy/player_backend.sh"; then
  echo "Mopidy player backend must not depend on Python" >&2
  exit 1
fi
printf 'Mopidy cover cache and local file URI decoding use Bash only: OK\n'

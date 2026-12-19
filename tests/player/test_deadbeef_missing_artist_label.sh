#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/bin" "$TMP_DIR/runtime" "$TMP_DIR/config" "$TMP_DIR/data" "$TMP_DIR/state" "$TMP_DIR/cache" "$TMP_DIR/home"
export PATH="$TMP_DIR/bin:$PATH"
export HOME="$TMP_DIR/home"
export XDG_RUNTIME_DIR="$TMP_DIR/runtime"
export XDG_CONFIG_HOME="$TMP_DIR/config"
export XDG_DATA_HOME="$TMP_DIR/data"
export XDG_STATE_HOME="$TMP_DIR/state"
export XDG_CACHE_HOME="$TMP_DIR/cache"

cat > "$TMP_DIR/bin/pgrep" <<'STUB'
#!/bin/bash
[[ "${1:-}" == "-x" && "${2:-}" == 'deadbeef(-main)?' ]]
STUB
cat > "$TMP_DIR/bin/deadbeef" <<'STUB'
#!/bin/bash
[[ "${1:-}" == "--nowplaying-tf" ]] || exit 1
# Playing track: empty artist and path, but a valid title and progress.
printf '1|0||2026|Album|180|15|-%s|%s|%s\n' "165" "${DB_PATH:-}" "${DB_TITLE:-Untitled track}"
STUB
chmod +x "$TMP_DIR/bin/pgrep" "$TMP_DIR/bin/deadbeef"

output="$("$ROOT/scripts/player" --priority deadbeef)"
jq -e '
  .player == "deadbeef" and
  .text == "DeaDBeeF" and
  .first_line == "" and
  .second_line == "2026 - Album" and
  .third_line == "Untitled track" and
  .status == ""
' <<< "$output" >/dev/null || {
    printf 'A playing DeaDBeeF track with an empty artist did not use the DeaDBeeF fallback label. JSON: %s\n' "$output" >&2
    exit 1
}

# A real artist remains the centered fallback text and is not replaced.
cat > "$TMP_DIR/bin/deadbeef" <<'STUB'
#!/bin/bash
[[ "${1:-}" == "--nowplaying-tf" ]] || exit 1
printf '1|0|Known Artist|2026|Album|180|15|-165|/tmp/track.flac|Named Track\n'
STUB
chmod +x "$TMP_DIR/bin/deadbeef"
output="$("$ROOT/scripts/player" --priority deadbeef)"
jq -e '.player == "deadbeef" and .text == "Known Artist" and .first_line == "Known Artist" and .third_line == "Named Track"' <<< "$output" >/dev/null || {
    printf 'A valid DeaDBeeF artist was not preserved. JSON: %s\n' "$output" >&2
    exit 1
}

printf 'DeaDBeeF missing-artist centered label and normal artist preservation: PASS\n'

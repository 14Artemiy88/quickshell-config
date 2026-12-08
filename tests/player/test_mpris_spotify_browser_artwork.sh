#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/runtime" "$TMP/config" "$TMP/data" "$TMP/state" "$TMP/cache"
export HOME="$TMP/home" XDG_CONFIG_HOME="$TMP/config" XDG_DATA_HOME="$TMP/data"
export XDG_STATE_HOME="$TMP/state" XDG_CACHE_HOME="$TMP/cache" XDG_RUNTIME_DIR="$TMP/runtime"
export QS_PROJECT_DIR="$ROOT" PATH="$TMP/bin:$PATH"
export ART_FILE="$TMP/spotify-artwork.jpg"
printf 'cover-version-one' > "$ART_FILE"
touch -d '2 seconds ago' "$ART_FILE"
export ART_URL="file://$ART_FILE"
export MPRIS_BROWSER="Playing$(printf '\037')Spotify Track$(printf '\037')Spotify Artist$(printf '\037')1000000$(printf '\037')60000000$(printf '\037')-00:59$(printf '\037')$ART_URL$(printf '\037')https://open.spotify.com/track/test"

cat > "$TMP/bin/playerctl" <<'STUB'
#!/usr/bin/env bash
if [[ "${1:-}" == "-l" ]]; then
    printf 'plasma-browser-integration\n'
    exit 0
fi
if [[ "${1:-}" == "-p" && "${3:-}" == "metadata" ]]; then
    printf '%s\n' "$MPRIS_BROWSER"
    exit 0
fi
exit 1
STUB
cat > "$TMP/bin/curl" <<'STUB'
#!/usr/bin/env bash
output=""; url=""
while (($#)); do
    case "$1" in
        --output|-o) output="$2"; shift 2 ;;
        *) url="$1"; shift ;;
    esac
done
[[ "$url" == file://* && -n "$output" ]] || exit 2
cp -- "${url#file://}" "$output"
STUB
cat > "$TMP/bin/mogrify" <<'STUB'
#!/usr/bin/env bash
input="${@: -1}"
[[ -s "$input" ]] || exit 2
cp -- "$input" "${input%.*}.png"
STUB
chmod +x "$TMP/bin/playerctl" "$TMP/bin/curl" "$TMP/bin/mogrify"

first_output="$("$ROOT/scripts/player" --priority plasma-browser-integration)"
first_image="$(jq -r '.image' <<< "$first_output")"
[[ "$first_image" == *'/mpris-art-'*.png && -s "$first_image" ]] || {
    echo "Spotify Web artUrl was not used: $first_output" >&2; exit 1;
}
[[ "$(cat "$first_image")" == 'cover-version-one' ]] || {
    echo 'first cached artwork does not match the MPRIS local file' >&2; exit 1;
}

# Keep both size and mtime identical: ctime must still invalidate the cache
# after a same-path rewrite, even when a file provider restores its old mtime.
cp -p -- "$ART_FILE" "$TMP/artwork-mtime-reference"
printf 'cover-version-two' > "$ART_FILE"
touch -r "$TMP/artwork-mtime-reference" "$ART_FILE"
second_output="$("$ROOT/scripts/player" --priority plasma-browser-integration)"
second_image="$(jq -r '.image' <<< "$second_output")"
[[ "$second_image" == *'/mpris-art-'*.png && -s "$second_image" ]] || {
    echo "updated Spotify Web artwork was not used: $second_output" >&2; exit 1;
}
[[ "$second_image" != "$first_image" ]] || {
    echo 'reused file:// artwork URL kept a stale cache entry' >&2; exit 1;
}
[[ "$(cat "$second_image")" == 'cover-version-two' ]] || {
    echo 'updated cache image contains stale artwork' >&2; exit 1;
}

echo 'MPRIS Spotify browser artwork and local-file cache identity: PASS'

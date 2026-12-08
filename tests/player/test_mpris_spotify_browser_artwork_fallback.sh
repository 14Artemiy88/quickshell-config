#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/runtime" "$TMP/config" "$TMP/data" "$TMP/state" "$TMP/cache" "$TMP/home"
export HOME="$TMP/home" XDG_CONFIG_HOME="$TMP/config" XDG_DATA_HOME="$TMP/data"
export XDG_STATE_HOME="$TMP/state" XDG_CACHE_HOME="$TMP/cache" XDG_RUNTIME_DIR="$TMP/runtime"
export QS_PROJECT_DIR="$ROOT" PATH="$TMP/bin:$PATH"
export ART_FILE="$TMP/plasma-browser-integration_artwork.jpg"
printf 'spotify-artwork-current-track' > "$ART_FILE"
export ART_URL="file://$ART_FILE"
export SPOTIFY_METADATA="Playing$(printf '\037')Spotify Track$(printf '\037')Spotify Artist$(printf '\037')1000000$(printf '\037')60000000$(printf '\037')-00:59$(printf '\037')$(printf '\037')https://open.spotify.com/track/current123"
export BROWSER_METADATA="Playing$(printf '\037')Spotify Track$(printf '\037')Spotify Artist$(printf '\037')$ART_URL$(printf '\037')https://open.spotify.com/track/current123"

cat > "$TMP/bin/playerctl" <<'STUB'
#!/usr/bin/env bash
if [[ "${1:-}" == "-l" ]]; then
    printf 'spotify\nplasma-browser-integration\n'
    exit 0
fi
if [[ "${1:-}" == "-p" && "${3:-}" == "metadata" ]]; then
    player="$2"
    format="${5:-}"
    if [[ "$format" == '{{ mpris:artUrl }}' ]]; then
        if [[ "$player" == "spotify" ]]; then
            printf '%s\n' "${SPOTIFY_ART_URL:-}"
        else
            printf '%s\n' "${ART_URL:-}"
        fi
        exit 0
    fi
    case "$player" in
        spotify) printf '%s\n' "$SPOTIFY_METADATA" ;;
        plasma-browser-integration) printf '%s\n' "$BROWSER_METADATA" ;;
        *) exit 1 ;;
    esac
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

# Native Spotify wins configured priority and has valid metadata, but no own
# artUrl. Use PBI's local artwork only because it reports the identical track.
output="$("$ROOT/scripts/player" --priority spotify plasma-browser-integration)"
image="$(jq -r '.image' <<< "$output")"
[[ "$(jq -r '.player' <<< "$output")" == spotify ]] || {
    printf 'Spotify should remain the selected backend: %s\n' "$output" >&2; exit 1;
}
[[ "$image" == *'/mpris-art-'*.png && -s "$image" ]] || {
    printf 'matching PBI artwork was not used as Spotify fallback: %s\n' "$output" >&2; exit 1;
}
[[ "$(cat "$image")" == 'spotify-artwork-current-track' ]] || {
    echo 'cached image does not contain the matching browser artwork' >&2; exit 1;
}

# A browser tab on a different track must never contribute its artwork to the
# native Spotify track, even though both MPRIS services are active.
export BROWSER_METADATA="Playing$(printf '\037')Unrelated Browser Track$(printf '\037')Other Artist$(printf '\037')$ART_URL$(printf '\037')https://open.spotify.com/track/unrelated999"
output="$("$ROOT/scripts/player" --priority spotify plasma-browser-integration)"
image="$(jq -r '.image' <<< "$output")"
[[ "$(jq -r '.player' <<< "$output")" == spotify && "$image" == "$ROOT/assets/1px.png" ]] || {
    printf 'unrelated browser art leaked into Spotify snapshot: %s\n' "$output" >&2; exit 1;
}

# Matching Spotify track IDs are authoritative when browser title formatting
# differs slightly between the two providers.
export BROWSER_METADATA="Playing$(printf '\037')Spotify Track (Remastered)$(printf '\037')Spotify Artist$(printf '\037')$ART_URL$(printf '\037')https://open.spotify.com/track/current123"
output="$("$ROOT/scripts/player" --priority spotify plasma-browser-integration)"
image="$(jq -r '.image' <<< "$output")"
[[ "$image" == *'/mpris-art-'*.png && -s "$image" ]] || {
    printf 'matching Spotify track ID was not accepted: %s\n' "$output" >&2; exit 1;
}

printf 'MPRIS Spotify native-to-browser artwork fallback and track identity: PASS\n'

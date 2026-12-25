#!/bin/bash
set -euo pipefail

SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
[[ "$SCRIPT_DIR" != "${BASH_SOURCE[0]}" ]] || SCRIPT_DIR=.
# Reuse the exact artwork resolver already used by the Player. This covers both
# Mopidy backends which expose images through get_images and file:// tracks whose
# album art is discovered beside the media file on disk.
source "$SCRIPT_DIR/../player.d/common.sh"
source "$SCRIPT_DIR/player_backend.sh"
MOPIDY_RPC_URL="${MOPIDY_RPC_URL:-http://localhost:6680/mopidy/rpc}"

rpc() {
    local method="$1"
    local params="{}"
    [[ -n "${2:-}" ]] && params="$2"

    curl -sS --connect-timeout 1 --max-time 3 \
        -H 'Content-Type: application/json' \
        -d "$(jq -cn --argjson params "$params" --arg method "$method" '{jsonrpc:"2.0",id:1,method:$method,params:$params}')" \
        "$MOPIDY_RPC_URL" 2>/dev/null
}

# Resolve artwork for the folder currently open in the browser by using the
# same function as the live Player. This matters for Mopidy-File: that backend
# does not implement get_images, while the Player can still show covers by
# scanning conventional image files beside the track (cover.jpg, folder.jpg,
# front.png, etc.). For image-capable backends the same resolver uses Mopidy's
# get_images lookup and its validated on-disk cache.
mopidy_folder_cover() {
    local folder_uri="${1:-}" browse_response="${2:-}" track_uris lookup_params lookup_json album_map first_track album_uri cover_path
    [[ -n "$folder_uri" && -n "$browse_response" ]] || return 0

    track_uris=$(jq -c '[.result[]? | select(((.type // "") | ascii_downcase) == "track") | .uri | select(type == "string" and length > 0)] | .[:5]' <<< "$browse_response" 2>/dev/null) || track_uris='[]'
    first_track=$(jq -r '.[0] // ""' <<< "$track_uris" 2>/dev/null) || first_track=""
    [[ -n "$first_track" ]] || return 0

    # Resolve Album.uri exactly as Player does from Track metadata. File-based
    # tracks may not be resolvable through lookup; their adjacent cover search
    # still works because mopidy_cover_for_track handles file:// before RPC.
    lookup_params=$(jq -cn --argjson tracks "$track_uris" '{uris:$tracks}') || lookup_params=''
    album_map='{}'
    if [[ -n "$lookup_params" ]]; then
        lookup_json=$(rpc 'core.library.lookup' "$lookup_params") || lookup_json='{}'
        album_map=$(jq -c --argjson tracks "$track_uris" '
            (.result // {}) as $lookup
            | reduce $tracks[] as $track ({ };
                .[$track] = ([($lookup[$track] // [])[]? | .album.uri? | select(type == "string" and length > 0)][0] // "")
              )
        ' <<< "$lookup_json" 2>/dev/null) || album_map='{}'
    fi
    album_uri=$(jq -r '[.[] | select(type == "string" and length > 0)][0] // ""' <<< "$album_map" 2>/dev/null) || album_uri=""

    # One invocation of the Player's resolver is enough for an album folder:
    # it checks adjacent local cover files first, then asks Mopidy for images
    # by the same Track + Album URIs used by the visible Player, and reuses the
    # exact same validated cache. Avoid five repeated RPC/download attempts.
    cover_path=$(mopidy_cover_for_track "$first_track" "$album_uri") || cover_path=""
    # The Player's compatibility fallback is intentionally not artwork;
    # don't display its placeholder in the folder header.
    if [[ -n "$cover_path" && "$cover_path" != "$DEFAULT_IMG" && "$cover_path" != */album_cover.png && -s "$cover_path" ]]; then
        printf '%s\n' "$cover_path"
    fi
}

folder_cover() {
    local uri="${1:-}" params response cover=""
    [[ -n "$uri" ]] || return 0
    params=$(jq -cn --arg uri "$uri" '{uri:$uri}') || return 0
    response=$(rpc 'core.library.browse' "$params") || response='{}'
    if jq -e 'any(.error?; . != null)' <<< "$response" >/dev/null 2>&1; then
        return 0
    fi
    cover=$(mopidy_folder_cover "$uri" "$response") || cover=""
    [[ -n "$cover" && -s "$cover" ]] && printf '%s\n' "$cover"
}

search_library() {
    local query="${1:-}"
    query="${query#${query%%[![:space:]]*}}"
    query="${query%${query##*[![:space:]]}}"

    if [[ -z "$query" ]]; then
        printf '{"ok":true,"results":[]}\n'
        return 0
    fi

    local params response
    params=$(jq -cn --arg q "$query" '{query:{any:[$q]},exact:false}')
    response=$(rpc 'core.library.search' "$params") || {
        printf '{"ok":false,"results":[],"error":"offline"}\n'
        return 0
    }

    jq -c '
        {
            ok: (any(.error?; . != null) | not),
            results: [
                .result[]?.tracks[]? |
                {
                    uri: (.uri // ""),
                    name: (.name // "Без названия"),
                    artist: ([.artists[]?.name] | join(", ")),
                    album: (.album.name // ""),
                    albumDate: (.album.date // ""),
                    duration: (.length // 0)
                }
                | select(.uri != "")
            ]
            | unique_by(.uri)
            | .[:100]
        }
    ' <<< "$response"
}

add_track() {
    local uri="${1:-}"
    [[ -n "$uri" ]] || exit 2
    rpc 'core.tracklist.add' "$(jq -cn --arg uri "$uri" '{uris:[$uri]}')" >/dev/null
}

collect_folder_tracks() {
    local uri="${1:-}"
    [[ -n "$uri" ]] || return 0

    local params response entry_type entry_uri
    params=$(jq -cn --arg uri "$uri" '{uri:$uri}')
    response=$(rpc 'core.library.browse' "$params") || return 0

    while IFS=$'\t' read -r entry_type entry_uri; do
        [[ -n "$entry_uri" ]] || continue
        if [[ "$entry_type" == "track" ]]; then
            printf '%s\n' "$entry_uri"
        elif [[ "$entry_type" == "directory" ]]; then
            collect_folder_tracks "$entry_uri"
        fi
    done < <(jq -r '.result[]? | [(.type // ""), (.uri // "")] | @tsv' <<< "$response")
}

add_folder() {
    local uri="${1:-}"
    [[ -n "$uri" ]] || exit 2

    local tracks_json
    tracks_json=$(collect_folder_tracks "$uri" | jq -R -s 'split("\n") | map(select(length > 0))')
    if [[ "$tracks_json" == "[]" ]]; then
        exit 0
    fi

    rpc 'core.tracklist.add' "$(jq -cn --argjson uris "$tracks_json" '{uris:$uris}')" >/dev/null
}

# Resolve external file-manager drops through Mopidy itself. Direct file URIs
# are looked up in one batch; directories are expanded with browse recursively
# so the widget never tries to enqueue directory URIs as if they were tracks.
DROP_RESOLVED_URIS=()
DROP_VISITED_DIRECTORIES=()
DROP_CANDIDATE_URIS=()
DROP_SKIPPED_SOURCES=0

append_unique_drop_uri() {
    local candidate="${1:-}" existing
    [[ -n "$candidate" ]] || return 0
    for existing in "${DROP_RESOLVED_URIS[@]}"; do
        [[ "$existing" == "$candidate" ]] && return 0
    done
    DROP_RESOLVED_URIS+=("$candidate")
}

collect_drop_directory_from_response() {
    local response="${1:-}" entry_type entry_uri
    [[ -n "$response" ]] || return 0
    while IFS=$'\t' read -r entry_type entry_uri; do
        [[ -n "$entry_uri" ]] || continue
        case "$entry_type" in
            track)
                append_unique_drop_uri "$entry_uri"
                ;;
            directory)
                collect_drop_directory "$entry_uri"
                ;;
        esac
    done < <(jq -r '.result[]? | select((.type // "") == "track" or (.type // "") == "directory") | [(.type // ""), (.uri // "")] | @tsv' <<< "$response" 2>/dev/null)
}

collect_drop_directory() {
    local uri="${1:-}" existing params response
    [[ -n "$uri" ]] || return 0
    for existing in "${DROP_VISITED_DIRECTORIES[@]}"; do
        [[ "$existing" == "$uri" ]] && return 0
    done
    # Bound recursion even if a backend exposes a cyclic directory graph.
    if ((${#DROP_VISITED_DIRECTORIES[@]} >= 128)); then
        DROP_SKIPPED_SOURCES=$((DROP_SKIPPED_SOURCES + 1))
        return 0
    fi
    DROP_VISITED_DIRECTORIES+=("$uri")

    params=$(jq -cn --arg uri "$uri" '{uri:$uri}') || {
        DROP_SKIPPED_SOURCES=$((DROP_SKIPPED_SOURCES + 1))
        return 0
    }
    response=$(rpc 'core.library.browse' "$params") || response=''
    if [[ -z "$response" ]] || ! jq -e '.error == null and (.result | type == "array")' >/dev/null 2>&1 <<< "$response"; then
        DROP_SKIPPED_SOURCES=$((DROP_SKIPPED_SOURCES + 1))
        return 0
    fi
    collect_drop_directory_from_response "$response"
}

resolve_dropped_uris() {
    local uri params response lookup_params lookup_response resolved
    DROP_RESOLVED_URIS=()
    DROP_VISITED_DIRECTORIES=()
    DROP_CANDIDATE_URIS=()
    DROP_SKIPPED_SOURCES=0

    for uri in "$@"; do
        # Only local file URLs are accepted. Shell arguments preserve each URL
        # intact; jq performs all JSON escaping, including spaces and Unicode.
        if [[ ! "$uri" =~ ^file:/// ]]; then
            DROP_SKIPPED_SOURCES=$((DROP_SKIPPED_SOURCES + 1))
            continue
        fi
        params=$(jq -cn --arg uri "$uri" '{uri:$uri}') || params=''
        response=''
        if [[ -n "$params" ]]; then
            response=$(rpc 'core.library.browse' "$params" 2>/dev/null || true)
        fi

        if [[ -n "$response" ]] && jq -e '.error == null and (.result | type == "array") and any(.result[]?; ((.type // "") == "track" or (.type // "") == "directory"))' >/dev/null 2>&1 <<< "$response"; then
            DROP_VISITED_DIRECTORIES+=("$uri")
            collect_drop_directory_from_response "$response"
        else
            # A file URI normally cannot be browsed as a directory. Validate
            # it later using the bulk lookup path before touching the queue.
            DROP_CANDIDATE_URIS+=("$uri")
        fi
    done

    if ((${#DROP_CANDIDATE_URIS[@]})); then
        lookup_params=$(printf '%s\n' "${DROP_CANDIDATE_URIS[@]}" | jq -Rsc 'split("\n") | map(select(length > 0)) | {uris:.}') || lookup_params=''
        lookup_response=''
        if [[ -n "$lookup_params" ]]; then
            lookup_response=$(rpc 'core.library.lookup' "$lookup_params" 2>/dev/null || true)
        fi
        if [[ -z "$lookup_response" ]] || jq -e '.error != null or (.result | type != "object")' >/dev/null 2>&1 <<< "$lookup_response"; then
            return 2
        fi
        for uri in "${DROP_CANDIDATE_URIS[@]}"; do
            resolved=$(jq -r --arg uri "$uri" '(.result[$uri] // []) | if type == "array" then length else 0 end' <<< "$lookup_response" 2>/dev/null || printf '0')
            if [[ "$resolved" =~ ^[0-9]+$ ]] && ((resolved > 0)); then
                append_unique_drop_uri "$uri"
            else
                DROP_SKIPPED_SOURCES=$((DROP_SKIPPED_SOURCES + 1))
            fi
        done
    fi

    ((${#DROP_RESOLVED_URIS[@]} > 0))
}

print_drop_error() {
    local error="${1:-drop_failed}" mode="${2:-add}"
    jq -cn --arg error "$error" --arg mode "$mode" --argjson skipped "$DROP_SKIPPED_SOURCES" \
        '{ok:false,error:$error,mode:$mode,added:0,skipped:$skipped}'
}

add_dropped() {
    local mode="${1:-add}"; shift || true
    local params response added_count snapshot old_tlids remove_params remove_response resolve_status removed_count actual_removed_count
    [[ "$mode" == "add" || "$mode" == "replace" ]] || { print_drop_error invalid_mode "$mode"; return 0; }
    if resolve_dropped_uris "$@"; then
        :
    else
        resolve_status=$?
        if ((resolve_status == 2)); then print_drop_error library_lookup_failed "$mode"
        else print_drop_error no_playable_files "$mode"; fi
        return 0
    fi

    params=$(printf '%s\n' "${DROP_RESOLVED_URIS[@]}" | jq -Rsc 'split("\n") | map(select(length > 0)) | {uris:.}') || params=''
    [[ -n "$params" ]] || { print_drop_error invalid_uri_list "$mode"; return 0; }

    old_tlids='[]'
    if [[ "$mode" == "replace" ]]; then
        snapshot=$(rpc 'core.tracklist.get_tl_tracks' 2>/dev/null) || snapshot=''
        if [[ -z "$snapshot" ]] || jq -e '.error != null or (.result | type != "array")' >/dev/null 2>&1 <<< "$snapshot"; then
            print_drop_error queue_snapshot_failed "$mode"
            return 0
        fi
        old_tlids=$(jq -c '[.result[]?.tlid | select(type == "number" and . >= 0 and floor == .)] | unique' <<< "$snapshot") || old_tlids='[]'
    fi

    # Add the new tracks before removing the old queue. If the add fails, the
    # user's existing playlist remains untouched. Removal targets only the
    # exact pre-drop tlids, preserving tracks added concurrently by other apps.
    response=$(rpc 'core.tracklist.add' "$params" 2>/dev/null) || response=''
    if [[ -z "$response" ]] || jq -e '.error != null or (.result | type != "array")' >/dev/null 2>&1 <<< "$response"; then
        print_drop_error tracklist_add_failed "$mode"
        return 0
    fi
    added_count=$(jq -r '.result | length' <<< "$response") || added_count=0
    if [[ ! "$added_count" =~ ^[0-9]+$ ]] || ((added_count < 1)); then
        print_drop_error tracklist_add_empty "$mode"
        return 0
    fi

    removed_count=0
    if [[ "$mode" == "replace" && "$old_tlids" != "[]" ]]; then
        removed_count=$(jq 'length' <<< "$old_tlids") || removed_count=0
        remove_params=$(jq -cn --argjson tlids "$old_tlids" '{criteria:{tlid:$tlids}}') || remove_params=''
        remove_response=''
        if [[ -n "$remove_params" ]]; then
            remove_response=$(rpc 'core.tracklist.remove' "$remove_params" 2>/dev/null || true)
        fi
        if [[ -z "$remove_response" ]] || jq -e '.error != null or (.result | type != "array")' >/dev/null 2>&1 <<< "$remove_response"; then
            jq -cn --arg mode "$mode" --argjson added "$added_count" --argjson skipped "$DROP_SKIPPED_SOURCES" \
                '{ok:false,error:"old_queue_remove_failed",mode:$mode,added:$added,removed:0,skipped:$skipped}'
            return 0
        fi
        actual_removed_count=$(jq -r '.result | length' <<< "$remove_response") || actual_removed_count=-1
        if [[ ! "$actual_removed_count" =~ ^[0-9]+$ ]] || ((actual_removed_count != removed_count)); then
            jq -cn --arg mode "$mode" --argjson added "$added_count" --argjson removed "$actual_removed_count" --argjson skipped "$DROP_SKIPPED_SOURCES" \
                '{ok:false,error:"old_queue_remove_failed",mode:$mode,added:$added,removed:$removed,skipped:$skipped}'
            return 0
        fi
    fi

    jq -cn --arg mode "$mode" --argjson added "$added_count" --argjson skipped "$DROP_SKIPPED_SOURCES" \
        --argjson removed "$removed_count" \
        '{ok:true,mode:$mode,added:$added,removed:$removed,skipped:$skipped}'
}

browse_library() {
    local uri="${1:-}"
    local params response folder_cover=""

    if [[ -n "$uri" ]]; then
        params=$(jq -cn --arg uri "$uri" '{uri:$uri}')
    else
        params='{"uri":null}'
    fi

    response=$(rpc 'core.library.browse' "$params") || {
        printf '{"ok":false,"entries":[],"error":"offline"}\n'
        return 0
    }

    if [[ -n "$uri" ]] && ! jq -e 'any(.error?; . != null)' <<< "$response" >/dev/null 2>&1; then
        folder_cover=$(mopidy_folder_cover "$uri" "$response") || folder_cover=""
    fi

    jq -c --arg folderCover "$folder_cover" '
        {
            ok: (any(.error?; . != null) | not),
            folderCover: $folderCover,
            entries: [
                .result[]? |
                select((.type // "") == "directory" or (.type // "") == "track") |
                {
                    type: (.type // ""),
                    uri: (.uri // ""),
                    name: (.name // "Без названия")
                }
                | select(.uri != "")
            ]
            | sort_by(if .type == "directory" then 0 else 1 end, (.name | ascii_downcase))
        }
    ' <<< "$response"
}

case "${1:-search}" in
    search)
        search_library "${2:-}"
        ;;
    add)
        add_track "${2:-}"
        ;;
    add_folder)
        add_folder "${2:-}"
        ;;
    add_dropped)
        shift
        add_dropped add "$@"
        ;;
    replace_dropped)
        shift
        add_dropped replace "$@"
        ;;
    browse)
        browse_library "${2:-}"
        ;;
    folder_cover)
        folder_cover "${2:-}"
        ;;
    *)
        printf 'usage: %s {search|browse|folder_cover|add|add_folder|add_dropped|replace_dropped} [query|uri...]\n' "$0" >&2
        exit 2
        ;;
esac

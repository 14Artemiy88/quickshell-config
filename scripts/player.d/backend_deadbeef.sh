#!/bin/bash

get_deadbeef_player_metadata() {
    # DeaDBeeF's process comm differs between packages/builds: some expose
    # `deadbeef-main`, while others expose `deadbeef`. pgrep accepts an extended
    # regular expression with -x, so match either complete name in one launch
    # rather than probing each spelling with a separate process.
    if ! pgrep -x 'deadbeef(-main)?' >/dev/null 2>&1; then
        return
    fi

    local title status artist year album duration position timeleft file_path image_path meta meta_output
    local is_playing is_paused artist_label
    # Query both playback-state flags explicitly. %ispaused% alone is not an
    # activity check: it evaluates to false both while Playing and while
    # stopped, which made an idle, open DeaDBeeF look like an active track.
    # Keep the title last so a literal pipe in it remains intact.
    # Strip only the known startup banner used by older DeaDBeeF builds.
    meta_output=$(player_run_bounded deadbeef --nowplaying-tf '$if(%isplaying%,1,0)|$if(%ispaused%,1,0)|%artist%|%year%|%album%|%length_seconds%|%playback_time_seconds%|-%playback_time_remaining%|%path%|%title%' 2>/dev/null) || return
    meta="$meta_output"
    # Strip the known startup banner only when it is the first line. Keep the
    # rest intact because a track title itself may contain embedded newlines.
    if [[ "$meta" == *$'\n'* && "${meta%%$'\n'*}" == starting\ deadbeef* ]]; then
        meta="${meta#*$'\n'}"
    fi
    [[ -n "$meta" ]] || return

    # Consume exactly the nine fixed separators using parameter expansion.
    # This preserves a pipe or newline in the final title field. Malformed
    # earlier fields remain fail-closed through the state/numeric checks.
    [[ "$meta" == *'|'* ]] || return; is_playing="${meta%%|*}"; meta="${meta#*|}"
    [[ "$meta" == *'|'* ]] || return; is_paused="${meta%%|*}"; meta="${meta#*|}"
    [[ "$meta" == *'|'* ]] || return; artist="${meta%%|*}"; meta="${meta#*|}"
    [[ "$meta" == *'|'* ]] || return; year="${meta%%|*}"; meta="${meta#*|}"
    [[ "$meta" == *'|'* ]] || return; album="${meta%%|*}"; meta="${meta#*|}"
    [[ "$meta" == *'|'* ]] || return; duration="${meta%%|*}"; meta="${meta#*|}"
    [[ "$meta" == *'|'* ]] || return; position="${meta%%|*}"; meta="${meta#*|}"
    [[ "$meta" == *'|'* ]] || return; timeleft="${meta%%|*}"; meta="${meta#*|}"
    [[ "$meta" == *'|'* ]] || return; file_path="${meta%%|*}"; title="${meta#*|}"
    # An empty/legacy stopped response is not an active source. A titleless
    # current item is still active when either playback flag is set.
    [[ "$is_playing" == "0" || "$is_playing" == "1" ]] || return
    [[ "$is_paused" == "0" || "$is_paused" == "1" ]] || return
    if [[ "$is_paused" == "1" ]]; then
        status="Paused"
    elif [[ "$is_playing" == "1" ]]; then
        status="Playing"
    else
        return
    fi

    # DeaDBeeF may emit the literal `nothing` for an unavailable title on some
    # builds; normalize it just like an empty title, but only after the explicit
    # state flags above have established that a track is really active.
    [[ "${title,,}" == "nothing" ]] && title=""
    if [[ -z "${title//[[:space:]]/}" ]]; then
        player_remember_empty_metadata_fallback "deadbeef" "${icons[$status]:-}"
        return
    fi

    [[ "$duration" =~ ^[0-9]+([.][0-9]+)?$ ]] || return
    [[ "$position" =~ ^[0-9]+([.][0-9]+)?$ ]] || return

    # Keep the centered no-cover label useful when a track has a title but
    # no artist tag. The metadata rows still receive the original empty artist;
    # only the fallback text uses the active backend name instead of Silence.
    artist_label="$artist"
    if [[ -z "${artist_label//[[:space:]]/}" || "${artist_label,,}" == "null" || "${artist_label,,}" == "unknown" ]]; then
        artist_label=$(player_backend_display_name "deadbeef")
    fi

    # Формируем строку альбома: "год - альбом" или просто альбом
    [[ -n "$year" && "$year" != "0" ]] && album="$year - $album"

    if [[ -f "$file_path" ]]; then
        image_path=$(get_album_img "$file_path")
    fi

    get_json \
        --first_line "$artist" \
        --second_line "$album" \
        --third_line "$title" \
        --timeleft "$timeleft" \
        --pos_ms "${position%%.*}000" \
        --dur_ms "${duration%%.*}000" \
        --status "${icons[$status]}" \
        --image "$image_path" \
        --artist "$artist_label" \
        --player "deadbeef"
}


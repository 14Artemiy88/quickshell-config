#!/bin/bash

get_mpv_player_metadata() {
    if ! pgrep -x mpv >/dev/null; then
        return
    fi

    local mpvsocket="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/mpvsocket"
    [[ ! -S "$mpvsocket" ]] && return

    local mpv_data title position duration path remaining timeleft field
    local -a mpv_fields=()

    mpv_data=$(player_run_bounded socat - "$mpvsocket" <<< $'{"command": ["get_property_string", "media-title"], "request_id": 1}\n{"command": ["get_property", "time-pos"], "request_id": 2}\n{"command": ["get_property", "duration"], "request_id": 3}\n{"command": ["get_property", "path"], "request_id": 4}\n{"command": ["get_property", "pause"], "request_id": 5}')

    # mpv returns four independent JSON documents. Extract them in one jq
    # process, emitting NUL-delimited fields so whitespace/newlines in titles
    # cannot shift the position, duration, or path columns. Calculate the
    # rounded remaining seconds in this same pass to avoid launching AWK and
    # `date` on each high-frequency Player poll.
    while IFS= read -r -d '' field; do
        mpv_fields+=("$field")
    done < <(jq -jrs '
        def field($id):
            [ .[] | select(.request_id == $id) |
                if has("data") then
                    if .data == null then "null" else (.data | tostring) end
                else "" end
            ][0] // "";
        def number($id): try (field($id) | tonumber) catch null;
        # GNU awk printf rounding follows the C library nearest-even rule
        # for exact half seconds. Preserve it rather than jq round half-away
        # behavior, so this optimization does not change displayed countdowns.
        def round_even:
            . as $value
            | ($value | floor) as $base
            | ($value - $base) as $fraction
            | if $fraction < 0.5 then $base
              elif $fraction > 0.5 then ($base + 1)
              elif ($base % 2) == 0 then $base
              else ($base + 1) end;
        [
            field(1),
            field(2),
            field(3),
            field(4),
            field(5),
            (number(2) as $position | number(3) as $duration |
                if $position != null and $duration != null and $duration > 0 then
                    ([($duration - $position), 0] | max | round_even | tostring)
                else "" end)
        ][] + "\u0000"
    ' <<< "$mpv_data")
    [[ ${#mpv_fields[@]} -eq 6 ]] || return
    title="${mpv_fields[0]}"
    position="${mpv_fields[1]}"
    duration="${mpv_fields[2]}"
    path="${mpv_fields[3]}"
    local paused="${mpv_fields[4]}"
    remaining="${mpv_fields[5]}"

    # A live mpv process/socket can exist while the IPC response is incomplete
    # (startup, track transition, or a transient IPC failure). Do not emit a
    # synthetic mpv payload: the dispatcher must be able to try the next player.
    local numeric_re='^[0-9]+([.][0-9]+)?$'
    [[ "$position" =~ $numeric_re ]] || return
    if [[ -z "${title//[[:space:]]/}" || "$title" == "null" ]]; then
        player_remember_empty_metadata_fallback "mpv" ""
        return
    fi

    # Some live streams do not expose a duration. Keep their metadata, but do
    # not invent a zero countdown or a progress range until duration is known.
    if [[ "$duration" == "null" || -z "$duration" ]]; then
        duration=""
        timeleft=""
    elif [[ "$duration" =~ $numeric_re ]]; then
        if [[ "$remaining" =~ ^[0-9]+$ ]]; then
            # Match `date -u -d @seconds +%H:%M:%S` without spawning another
            # process. Its hour field wraps at 24; trim a leading 00: just as
            # before so tracks shorter than an hour display MM:SS.
            local remaining_seconds=$((10#$remaining))
            printf -v timeleft '%02d:%02d:%02d' \
                "$(((remaining_seconds / 3600) % 24))" \
                "$(((remaining_seconds / 60) % 60))" \
                "$((remaining_seconds % 60))"
            timeleft=${timeleft##00:}
            timeleft="-$timeleft"
        else
            # A zero duration is another common representation of an unknown
            # length for live streams. Keep metadata without a fake countdown.
            duration=""
            timeleft=""
        fi
    else
        return
    fi

    [[ "$path" == "null" ]] && path=""

    # Preserve metadata literally; get_json handles JSON escaping via jq.

    # Refresh the current video frame at most once per minute. Snapshot names
    # are keyed by media path (not title) and versioned so QtQuick.Image sees
    # a new URL after each refresh. On capture failure, the last valid frame is
    # retained; with no previous frame, use the transparent fallback.
    local image_path
    image_path=$(get_mpv_snapshot "$path" "$position" false 60) || image_path=""
    [[ -s "$image_path" ]] || image_path="$DEFAULT_IMG"

    local status_icon=""
    case "${paused,,}" in
        true|1|yes) status_icon="${icons[paused]}" ;;
        false|0|no) status_icon="${icons[playing]}" ;;
    esac


    get_json \
        --first_line "$title" \
        --timeleft "$timeleft" \
        --pos_ms "${position%%.*}" \
        --dur_ms "${duration%%.*}" \
        --status "$status_icon" \
        --image "$image_path" \
        --artist "$DEFAULT_TEXT" \
        --player "mpv"
}

# Получение метаданных через playerctl

#!/bin/bash

# Cache the playerctl inventory for this one Player-script invocation. The
# process is short-lived and metadata polling starts a fresh script each time,
# so this cache avoids duplicate `playerctl -l` launches without keeping stale
# player presence across UI refreshes.
declare -ag PLAYERCTL_ACTIVE_PLAYERS_CACHE=()
declare -g PLAYERCTL_ACTIVE_PLAYERS_CACHE_LOADED=0
# The Player dispatcher preflights browser metadata to give an active Jitsi/Talk
# call priority over paused desktop players. Reuse that exact response if the
# normal backend loop reaches the browser later in the same invocation.
declare -g PLAYERCTL_PREFETCHED_PLAYER=""
declare -g PLAYERCTL_PREFETCHED_METADATA=""

load_playerctl_active_players() {
    [[ "$PLAYERCTL_ACTIVE_PLAYERS_CACHE_LOADED" == "1" ]] && return 0
    PLAYERCTL_ACTIVE_PLAYERS_CACHE_LOADED=1
    PLAYERCTL_ACTIVE_PLAYERS_CACHE=()

    local listing=""
    listing=$(player_run_bounded playerctl -l 2>/dev/null) || listing=""
    if [[ -n "$listing" ]]; then
        mapfile -t PLAYERCTL_ACTIVE_PLAYERS_CACHE <<< "$listing"
    fi
}

mpris_player_is_active() {
    local player="${1:-}" candidate
    [[ -n "$player" ]] || return 1
    load_playerctl_active_players
    for candidate in "${PLAYERCTL_ACTIVE_PLAYERS_CACHE[@]}"; do
        [[ "$candidate" == "$player" ]] && return 0
    done
    return 1
}

# Return the hostname from an absolute URI without spawning an external
# parser. MPRIS xesam:url values are normally HTTP(S), but accept any URI
# scheme so the site-specific handling remains robust if the browser changes
# how it exposes the URL. Userinfo and an optional port are not part of host.
mpris_url_host() {
    local url="${1:-}" authority host
    [[ "$url" =~ ^[A-Za-z][A-Za-z0-9+.-]*://([^/?#]+) ]] || return 1
    authority="${BASH_REMATCH[1]}"
    authority="${authority##*@}"
    if [[ "$authority" == \[* ]]; then
        host="${authority#\[}"
        host="${host%%\]*}"
    else
        host="${authority%%:*}"
    fi
    [[ -n "$host" ]] || return 1
    printf '%s' "${host,,}"
}

# Normalize track identity fields from two MPRIS services before considering
# artwork from Plasma Browser Integration as a fallback for the native Spotify
# service. Bash word splitting deliberately collapses runs of whitespace while
# preserving the actual text; no external process is needed on this rare path.
mpris_normalize_track_identity() {
    local value="${1:-}"
    local -a words=()
    value="${value,,}"
    read -r -a words <<< "$value"
    printf '%s' "${words[*]}"
}

mpris_spotify_track_id() {
    local value="${1:-}"
    if [[ "$value" =~ spotify\.com/track/([[:alnum:]]+) ]]; then
        printf '%s' "${BASH_REMATCH[1]}"
        return 0
    fi
    return 1
}

# Spotify's own MPRIS service can expose correct track metadata but omit
# mpris:artUrl, while Plasma Browser Integration exposes the artwork as a
# temporary file:// URL. Only borrow that URL when PBI reports the same track;
# otherwise an unrelated browser tab could put its cover on the Spotify track.
mpris_spotify_browser_artwork_url() {
    local spotify_title="${1:-}" spotify_artist="${2:-}" spotify_url="${3:-}"
    local metadata remaining status browser_title browser_artist browser_image browser_url
    local expected_title expected_artist actual_title actual_artist expected_id actual_id
    local s=$'\x1f'
    local params='{{status}}'"${s}"'{{xesam:title}}'"${s}"'{{artist}}'"${s}"'{{mpris:artUrl}}'"${s}"'{{xesam:url}}'
    local -a fields=()

    [[ -n "$spotify_title" && -n "$spotify_artist" ]] || return 1
    mpris_player_is_active "plasma-browser-integration" || return 1
    metadata=$(player_run_bounded playerctl -p "plasma-browser-integration" metadata -f "$params" 2>/dev/null) || return 1
    [[ -n "$metadata" ]] || return 1

    remaining="$metadata"
    while [[ "$remaining" == *"$s"* ]]; do
        fields+=("${remaining%%"$s"*}")
        remaining="${remaining#*"$s"}"
    done
    fields+=("$remaining")
    [[ ${#fields[@]} -eq 5 ]] || return 1

    status="${fields[0]}"
    browser_title="${fields[1]}"
    browser_artist="${fields[2]}"
    browser_image="${fields[3]}"
    browser_url="${fields[4]}"
    [[ "$status" == "Playing" || "$status" == "Paused" ]] || return 1
    [[ -n "$browser_image" && "$browser_image" != "null" ]] || return 1

    expected_id="$(mpris_spotify_track_id "$spotify_url" 2>/dev/null || true)"
    actual_id="$(mpris_spotify_track_id "$browser_url" 2>/dev/null || true)"
    if [[ -n "$expected_id" && -n "$actual_id" ]]; then
        [[ "$expected_id" == "$actual_id" ]] || return 1
    else
        expected_title="$(mpris_normalize_track_identity "$spotify_title")"
        actual_title="$(mpris_normalize_track_identity "$browser_title")"
        expected_artist="$(mpris_normalize_track_identity "$spotify_artist")"
        actual_artist="$(mpris_normalize_track_identity "$browser_artist")"
        [[ -n "$expected_title" && "$expected_title" == "$actual_title" ]] || return 1
        [[ -n "$expected_artist" && "$expected_artist" == "$actual_artist" ]] || return 1
    fi

    printf '%s\n' "$browser_image"
}

get_mpris_player_metadata() {
    local player="$1"
    local image="$DEFAULT_IMG"
    local service="$DEFAULT_TEXT"
    # Use a single-byte delimiter: Bash splits IFS bytewise, so a multi-byte
    # Unicode separator can collide with UTF-8 bytes inside titles/artists.
    local s=$'\x1f'
    local params='{{status}}'"${s}"'{{xesam:title}}'"${s}"'{{artist}}'"${s}"'{{position}}'"${s}"'{{mpris:length}}'"${s}${s}"'{{mpris:artUrl}}'"${s}"'{{xesam:url}}'
    local metadata status title artist position len timeleft img url

    [[ -n "$player" ]] || return
    if [[ "$player" != "playerctl" ]]; then
        mpris_player_is_active "$player" || return
    fi

    if [[ "${PLAYERCTL_PREFETCHED_PLAYER:-}" == "$player" ]]; then
        metadata="${PLAYERCTL_PREFETCHED_METADATA:-}"
        # Consume once. If this response is incomplete during a track/service
        # transition, a later fallback attempt can perform a fresh query.
        PLAYERCTL_PREFETCHED_PLAYER=""
        PLAYERCTL_PREFETCHED_METADATA=""
    elif [[ "$player" == "playerctl" ]]; then
        metadata=$(player_run_bounded playerctl metadata -f "$params" 2>/dev/null)
    else
        metadata=$(player_run_bounded playerctl -p "$player" metadata -f "$params" 2>/dev/null)
    fi
    [[ -z "$metadata" ]] && return

    # Parse fields from the complete metadata string rather than using `read`.
    # `read` stops at an embedded newline, which can truncate a title/artist
    # and shift every following field. Parameter expansion preserves embedded
    # newlines while splitting only on our single-byte separator.
    local remaining_metadata="$metadata"
    local -a metadata_fields=()
    while [[ "$remaining_metadata" == *"$s"* ]]; do
        metadata_fields+=("${remaining_metadata%%"$s"*}")
        remaining_metadata="${remaining_metadata#*"$s"}"
    done
    metadata_fields+=("$remaining_metadata")
    [[ ${#metadata_fields[@]} -eq 8 ]] || return
    status="${metadata_fields[0]}"
    title="${metadata_fields[1]}"
    artist="${metadata_fields[2]}"
    position="${metadata_fields[3]}"
    len="${metadata_fields[4]}"
    timeleft="${metadata_fields[5]}"
    img="${metadata_fields[6]}"
    url="${metadata_fields[7]}"

    # A registered MPRIS service may be stopped or temporarily expose stale,
    # incomplete metadata while switching tracks. Such a response must not
    # claim the PlayerWidget and prevent the next configured backend from
    # being queried.
    [[ "$status" == "Playing" || "$status" == "Paused" ]] || return
    # Some browser integrations expose the Talk URL while returning an empty
    # title; let the site-specific fallback below recover the room name rather
    # than abandoning this backend and emitting the global "silence" payload.
    local is_talk_url=false
    local url_host=""
    url_host="$(mpris_url_host "$url" 2>/dev/null || true)"
    if [[ "$player" == "plasma-browser-integration" && "$url_host" == "talk.sima-team.ru" ]]; then
        is_talk_url=true
    fi
    local title_missing=false
    if [[ -z "${title//[[:space:]]/}" || "$title" == "null" ]]; then
        if [[ "$is_talk_url" == true ]]; then
            title=""
        else
            title_missing=true
        fi
    fi

    local numeric_re='^[0-9]+([.][0-9]+)?$'
    if [[ -n "$position" && "$position" != "null" && ! "$position" =~ $numeric_re ]]; then
        return
    fi
    if [[ "$position" == "null" ]]; then position=""; fi
    if [[ "$len" == "null" ]]; then len=""; fi
    if [[ -n "$len" && ! "$len" =~ $numeric_re ]]; then return; fi
    # Live browser calls (for example Jitsi) have no MPRIS duration or
    # position. Keep the derived time-left field optional and calculate it
    # locally for ordinary integer microsecond values; never ask playerctl to
    # subtract NULL metadata, which aborts its entire format operation.
    timeleft=""
    if [[ "$position" =~ ^[0-9]+$ && "$len" =~ ^[0-9]+$ ]]; then
        local remaining_seconds=$(((len - position) / 1000000))
        (( remaining_seconds < 0 )) && remaining_seconds=0
        if (( remaining_seconds >= 3600 )); then
            printf -v timeleft -- '-%d:%02d:%02d' "$((remaining_seconds / 3600))" "$(((remaining_seconds / 60) % 60))" "$((remaining_seconds % 60))"
        else
            printf -v timeleft -- '-%02d:%02d' "$((remaining_seconds / 60))" "$((remaining_seconds % 60))"
        fi
    fi

    [[ "$player" == "org.telegram.desktop" && "$status" != "Playing" ]] && return

    # An otherwise valid active MPRIS response with an empty title is a useful
    # final fallback, not a complete track. Remember it and allow the
    # dispatcher to continue through the configured backend priority first.
    if [[ "$title_missing" == true ]]; then
        player_remember_empty_metadata_fallback "$player" "${icons[$status]:-}"
        return
    fi

    # KDE's browser MPRIS integration reports Talk/Jitsi rooms with a generic
    # suffix (for example "Teamf | Talk" or "Teamf | Jitsi Meet"). The Player's
    # centered no-art fallback uses the `text` field, so keep that field
    # meaningful for active calls instead of showing "silence"/"no image".
    # Restrict the override to the Talk host or an explicit Talk/Jitsi suffix
    # so ordinary browser media keeps its existing display behavior.
    if [[ "$player" == "plasma-browser-integration" ]] && \
       { [[ "$is_talk_url" == true ]] || [[ "$title" == *" | Talk" ]] || [[ "$title" == *" | Jitsi Meet" ]]; }; then
        # Support both suffixes because different browser builds report the
        # same Talk room as either "Room | Talk" or "Room | Jitsi Meet".
        # For the exact Talk hostname, take everything before the first pipe:
        # browser builds have used more than these two suffix labels.
        if [[ "$is_talk_url" == true ]]; then
            title="${title%%|*}"
            title="${title#"${title%%[![:space:]]*}"}"
            title="${title%"${title##*[![:space:]]}"}"
        else
            title="${title% | Talk}"
            title="${title% | Jitsi Meet}"
        fi
        # Browser metadata may expose a generic label rather than the room
        # name. In that case, recover the room from the URL path.
        if [[ -z "${title//[[:space:]]/}" || "${title,,}" == "null" || "${title,,}" == "talk" || "${title,,}" == "jitsi meet" || "${title,,}" == "silence" || "${title,,}" == "no image" ]]; then
            local url_path="${url#*://}"
            if [[ "$url_path" == */* ]]; then
                url_path="${url_path#*/}"
            else
                url_path=""
            fi
            url_path="${url_path%%[?#]*}"
            url_path="${url_path%/}"
            if [[ -n "$url_path" ]]; then
                title="${url_path##*/}"
            else
                title="talk"
            fi
        fi
        service="$title"
    fi

    case "$title" in
        *"Кинопоиск"*) service="kinopoisk"; title=${title/" — смотреть онлайн в хорошем качестве — Кинопоиск"/} ;;
        *"Twitch"*)    service="twitch";    title=${title/" - Twitch"/}; service=$title; ;;
        *"VK"*)        service="vk";        title=${title/"VK Видео — смотрѣть безплатно"/} ;;
        *"Телемост"*)
            get_json \
                --image "$DEFAULT_IMG" \
                --artist "telemost" \
                --player "$player"
            return ;;
    esac

    case "$url" in
        *"youtube.com/"*|*"youtu.be/"*|*"googlevideo.com/"*|*"soundcloud.com/"*)
            service="${artist:-youtube}"
            ;;
        *"spotify.com/"*)
            service="${artist:-spotify}"
            # Spotify Web exposes artwork through mpris:artUrl even though
            # xesam:url is an open.spotify.com track page. Resolve that artwork
            # just like any other MPRIS source, including local file:// URIs.
            image=$(get_image "$img" "$player")
            # The native Spotify service is often selected before Plasma
            # Browser Integration by the configured priority. If it reports
            # the track but has no usable cover, borrow PBI's temporary art
            # file only after confirming that both services describe the same
            # Spotify track. Never use an unrelated/stale browser tab's cover.
            if [[ "$player" == "spotify" && "$image" == "$DEFAULT_IMG" ]]; then
                local browser_artwork_url=""
                browser_artwork_url=$(mpris_spotify_browser_artwork_url "$title" "$artist" "$url") || browser_artwork_url=""
                if [[ -n "$browser_artwork_url" ]]; then
                    image=$(get_image "$browser_artwork_url" "plasma-browser-integration")
                fi
            fi
            ;;
        *)
            image=$(get_image "$img" "$player")
            ;;
    esac

    # get_json serializes all string fields through jq --arg. Keep the original
    # title intact here: manual escaping would alter backslashes and make quotes
    # appear with an extra slash in the displayed metadata.

    # Emit progress only if both position and duration are usable numeric
    # values. Metadata-only/live items remain displayable without a fake 0%.
    # Duration is reported in microseconds and is already validated as a
    # decimal string above. Check for any non-zero digit using Bash built-ins
    # instead of spawning awk on every successful MPRIS poll.
    local duration_nonzero="${len//./}"
    duration_nonzero="${duration_nonzero//0/}"
    if [[ "$position" =~ $numeric_re && "$len" =~ $numeric_re && -n "$duration_nonzero" ]]; then
        get_json \
            --first_line "$title" \
            --second_line "$artist" \
            --timeleft "$timeleft" \
            --pos_ms "$position" \
            --dur_ms "$len" \
            --status "${icons[$status]:-}" \
            --image "$image" \
            --artist "$service" \
            --player "$player"
    else
        get_json \
            --first_line "$title" \
            --second_line "$artist" \
            --timeleft "$timeleft" \
            --status "${icons[$status]:-}" \
            --image "$image" \
            --artist "$service" \
            --player "$player"
    fi
}


# Получение метаданных DeadBeeF

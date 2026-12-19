#!/bin/bash

weather_gismeteo_fetch_into() {
    local output_name="$1"
    local token="$2"
    local endpoint_type="$3"
    local params="$4"
    local expected_type
    case "$endpoint_type" in
        current) expected_type="object" ;;
        forecast|forecast/aggregate) expected_type="array" ;;
        *)
            echo "weather: unsupported Gismeteo endpoint type: $endpoint_type" >&2
            return 1
            ;;
    esac

    WEATHER_FETCH_DIR="$(mktemp -d "${TMPDIR:-/tmp}/qsw-weather.XXXXXX")" || return 1
    WEATHER_FETCH_HEADER_FIFO="$WEATHER_FETCH_DIR/header"
    WEATHER_FETCH_BODY_FIFO="$WEATHER_FETCH_DIR/body"
    WEATHER_FETCH_PAYLOAD_FILE="$WEATHER_FETCH_DIR/payload"
    WEATHER_FETCH_CURL_PID=""
    WEATHER_FETCH_JQ_PID=""
    if ! mkfifo "$WEATHER_FETCH_HEADER_FIFO" "$WEATHER_FETCH_BODY_FIFO"; then
        rm -rf -- "$WEATHER_FETCH_DIR"
        WEATHER_FETCH_DIR=""
        return 1
    fi

    # Start jq first so it can open the body FIFO for reading. Curl reads the
    # sensitive header from a separate FIFO and writes the response directly
    # into jq; both are direct children whose PIDs the worker's EXIT trap owns.
    jq -cs --arg expected_type "$expected_type" \
        'def normalize_icon:
             if type == "object" then (.icon // "") else . end
             | if type == "number" and floor == . then tostring
               elif type == "string" then .
               else "" end;
         def normalize_item:
             if type != "object" then error("invalid Gismeteo weather item")
             else . + {source: "Gismeteo"}
                  | .icon = (if has("icon") then (.icon | normalize_icon) else "" end)
             end;
         if length != 1 then empty
         elif (.[0] | type) != "object" then empty
         else .[0].response
              | if type == $expected_type then select(length > 0) else empty end
              | if $expected_type == "object" then normalize_item
                else map(normalize_item) end
         end' \
        < "$WEATHER_FETCH_BODY_FIFO" > "$WEATHER_FETCH_PAYLOAD_FILE" &
    WEATHER_FETCH_JQ_PID=$!

    curl -sfS \
        --connect-timeout "$WEATHER_CURL_CONNECT_TIMEOUT" \
        --max-time "$WEATHER_CURL_MAX_TIME" \
        --max-filesize 4194304 \
        --header @- \
        "https://api.gismeteo.net/v2/weather/$endpoint_type/4517/$params" \
        < "$WEATHER_FETCH_HEADER_FIFO" > "$WEATHER_FETCH_BODY_FIFO" &
    WEATHER_FETCH_CURL_PID=$!

    if ! printf 'X-Gismeteo-Token: %s\n' "$token" > "$WEATHER_FETCH_HEADER_FIFO"; then
        return 1
    fi

    wait "$WEATHER_FETCH_CURL_PID"
    local curl_status=$?
    WEATHER_FETCH_CURL_PID=""
    wait "$WEATHER_FETCH_JQ_PID"
    local jq_status=$?
    WEATHER_FETCH_JQ_PID=""

    if (( curl_status != 0 || jq_status != 0 )); then
        return 1
    fi
    local response_payload
    response_payload=$(<"$WEATHER_FETCH_PAYLOAD_FILE")
    printf -v "$output_name" '%s' "$response_payload"
    rm -rf -- "$WEATHER_FETCH_DIR"
    WEATHER_FETCH_DIR=""
    return 0
}

# Retain the original stdout-returning helper for external shell callers. The
# Weather service itself uses the *_into variant to own fetch child processes.
weather_gismeteo_fetch() {
    local payload=""
    weather_gismeteo_fetch_into payload "$@" || return 1
    printf '%s\n' "$payload"
}

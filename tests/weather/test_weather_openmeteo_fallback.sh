#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/config" "$TMP/cache/weather" "$TMP/data" "$TMP/state" "$TMP/home"
printf '%s\n' '{"weatherToken":"test-token"}' > "$TMP/config/secrets.json"
export HOME="$TMP/home"
export QS_PROJECT_DIR="$ROOT"
export QS_CONFIG_DIR="$TMP/config"
export QS_DATA_DIR="$TMP/data"
export QS_STATE_DIR="$TMP/state"
export QS_CACHE_DIR="$TMP/cache"
export WEATHER_MOCK_LOG="$TMP/curl.log"
export PATH="$TMP/bin:$PATH"

assert_current_contract() {
    jq -e '
        (.source | type) == "string"
        and (.date.unix | type) == "number"
        and (.temperature.air.C | type) == "number"
        and (.temperature.comfort.C | type) == "number"
        and (.wind.speed.m_s | type) == "number"
        and (.wind.speed.km_h | type) == "number"
        and (.wind.speed.mi_h | type) == "number"
        and (.wind.direction.degree | type) == "number"
        and (.wind.direction.scale_8 | type) == "number"
        and (.pressure.h_pa | type) == "number"
        and (.pressure.mm_hg_atm | type) == "number"
        and (.pressure.in_hg | type) == "number"
        and (.description.full | type) == "string"
        and (.icon | type) == "string"
    ' "$1" >/dev/null
}

assert_hourly_contract() {
    jq -e 'type == "array" and length > 0 and all(.[ ];
        (.source | type) == "string"
        and (.date.unix | type) == "number"
        and (.temperature.air.C | type) == "number"
        and (.description.full | type) == "string"
        and (.icon | type) == "string"
    )' "$1" >/dev/null
}

assert_daily_contract() {
    jq -e 'type == "array" and length > 0 and all(.[ ];
        (.source | type) == "string"
        and (.date.unix | type) == "number"
        and (.temperature.air.max.C | type) == "number"
        and (.temperature.air.min.C | type) == "number"
        and (.description.full | type) == "string"
        and (.icon | type) == "string"
    )' "$1" >/dev/null
}

cat > "$TMP/bin/curl" <<'MOCK_CURL'
#!/bin/bash
set -euo pipefail
has_header=false
for arg in "$@"; do [[ "$arg" == "@-" ]] && has_header=true; done
if [[ "$has_header" == true ]]; then
    IFS= read -r header
    [[ "$header" == 'X-Gismeteo-Token: test-token' ]]
    if [[ "${WEATHER_GISMETEO_RECOVER:-false}" == true ]]; then
        url="${!#}"
        case "$url" in
            */current/*)
                printf '%s\n' '{"response":{"date":{"unix":1800000000},"temperature":{"air":{"C":21},"comfort":{"C":20}},"wind":{"speed":{"m_s":1.5,"km_h":5.4,"mi_h":3.36},"direction":{"degree":90,"scale_8":3}},"pressure":{"h_pa":1000,"mm_hg_atm":750.06,"in_hg":29.53},"description":{"full":"Ясно"},"icon":{"icon":"d_2","gm":null}}}'
                ;;
            */forecast/aggregate/*)
                printf '%s\n' '{"response":[{"date":{"unix":1800000000},"temperature":{"air":{"max":{"C":15},"min":{"C":7}}},"description":{"full":"Слабый дождь"},"icon":{"icon":"d_61","gm":null}}]}'
                ;;
            */forecast/*)
                printf '%s\n' '{"response":[{"date":{"unix":1800000000},"temperature":{"air":{"C":12}},"description":{"full":"Преимущественно ясно"},"icon":"d_2"}]}'
                ;;
            *) echo "unexpected Gismeteo URL: $url" >&2; exit 93 ;;
        esac
        printf 'gismeteo-success\n' >> "$WEATHER_MOCK_LOG"
        exit 0
    fi
    printf 'gismeteo\n' >> "$WEATHER_MOCK_LOG"
    exit 7
fi
if [[ "${WEATHER_FAIL_OPENMETEO:-false}" == true ]]; then
    printf 'openmeteo-failed\n' >> "$WEATHER_MOCK_LOG"
    exit 7
fi
if [[ "${WEATHER_HANG_OPENMETEO:-false}" == true ]]; then
    printf '%s\n' "$$" > "$WEATHER_OPENMETEO_PID_FILE"
    sleep 30 &
    sleep_pid=$!
    trap 'kill "$sleep_pid" 2>/dev/null || true; wait "$sleep_pid" 2>/dev/null || true; exit 143' TERM INT HUP
    wait "$sleep_pid"
    exit 0
fi
url="${!#}"
case "$url" in
    *'&current='*)
        if [[ "${WEATHER_INVALID_OPENMETEO:-false}" == true ]]; then
            printf '%s\n' '{"current":{"time":1800000000,"temperature_2m":12.5,"apparent_temperature":10.2,"weather_code":999,"wind_speed_10m":3.6,"wind_direction_10m":90,"pressure_msl":1013}}'
        else
            printf '%s\n' "{\"current\":{\"time\":1800000000,\"temperature_2m\":12.5,\"apparent_temperature\":10.2,\"weather_code\":2,\"wind_speed_10m\":${WEATHER_WIND_SPEED:-3.6},\"wind_direction_10m\":${WEATHER_WIND_DIRECTION:-90},\"pressure_msl\":${WEATHER_PRESSURE_MSL:-1013}}}"
        fi
        printf 'openmeteo-current\n' >> "$WEATHER_MOCK_LOG"
        ;;
    *'&hourly='*)
        if [[ "${WEATHER_MISMATCH_HOURLY:-false}" == true ]]; then
            printf '%s\n' '{"hourly":{"time":[1800000000,1800003600],"temperature_2m":[12],"weather_code":[1,3]}}'
        else
            printf '%s\n' '{"hourly":{"time":[1800000000,1800003600],"temperature_2m":[12,13],"weather_code":[1,3]}}'
        fi
        printf 'openmeteo-hourly\n' >> "$WEATHER_MOCK_LOG"
        ;;
    *'&daily='*)
        if [[ "${WEATHER_INVALID_DAILY_RANGE:-false}" == true ]]; then
            printf '%s\n' '{"daily":{"time":[1800000000],"temperature_2m_max":[7],"temperature_2m_min":[15],"weather_code":[61]}}'
        else
            printf '%s\n' '{"daily":{"time":[1800000000,1800086400],"temperature_2m_max":[15,16],"temperature_2m_min":[7,8],"weather_code":[61,0]}}'
        fi
        printf 'openmeteo-daily\n' >> "$WEATHER_MOCK_LOG"
        ;;
    *)
        echo "unexpected URL: $url" >&2
        exit 92
        ;;
esac
MOCK_CURL
chmod +x "$TMP/bin/curl"

# Explicit Gismeteo mode must never query Open-Meteo.
: > "$WEATHER_MOCK_LOG"
WEATHER_GISMETEO_RECOVER=true WEATHER_CACHE_TTL=0 \
    "$ROOT/scripts/weather" now --provider gismeteo > "$TMP/gismeteo.json"
jq -e '.source == "Gismeteo" and .date.unix == 1800000000 and .temperature.air.C == 21 and .temperature.comfort.C == 20 and .wind.speed.m_s == 1.5 and .wind.direction.scale_8 == 3 and .pressure.mm_hg_atm == 750.06 and .description.full == "Ясно" and .icon == "d_2" and (.icon | type) == "string"' "$TMP/gismeteo.json" >/dev/null
assert_current_contract "$TMP/gismeteo.json"
[[ "$(grep -c '^gismeteo-success$' "$WEATHER_MOCK_LOG")" -eq 1 ]]
! grep -q '^openmeteo-' "$WEATHER_MOCK_LOG"
WEATHER_GISMETEO_RECOVER=true WEATHER_CACHE_TTL=0 \
    "$ROOT/scripts/weather" day --provider gismeteo > "$TMP/gismeteo-day.json"
jq -e 'length == 1 and .[0].source == "Gismeteo" and .[0].date.unix == 1800000000 and .[0].temperature.air.C == 12 and .[0].description.full == "Преимущественно ясно" and .[0].icon == "d_2" and (.[0].icon | type) == "string"' "$TMP/gismeteo-day.json" >/dev/null
assert_hourly_contract "$TMP/gismeteo-day.json"
WEATHER_GISMETEO_RECOVER=true WEATHER_CACHE_TTL=0 \
    "$ROOT/scripts/weather" week --provider gismeteo > "$TMP/gismeteo-week.json"
jq -e 'length == 1 and .[0].source == "Gismeteo" and .[0].temperature.air.max.C == 15 and .[0].temperature.air.min.C == 7 and .[0].icon == "d_61" and (.[0].icon | type) == "string"' "$TMP/gismeteo-week.json" >/dev/null
assert_daily_contract "$TMP/gismeteo-week.json"

# Explicit Open-Meteo mode fetches current/hourly/daily directly, without
# contacting Gismeteo even though its token is configured.
: > "$WEATHER_MOCK_LOG"
WEATHER_CACHE_TTL=0 "$ROOT/scripts/weather" now --provider openmeteo --latitude 55.75 --longitude 37.62 > "$TMP/now.json"
jq -e '.source == "Open-Meteo" and .date.unix == 1800000000 and .temperature.air.C == 12.5 and .temperature.comfort.C == 10.2 and .wind.speed.m_s == 3.6 and .wind.speed.km_h == 13 and .wind.speed.mi_h == 8.1 and .wind.direction.degree == 90 and .wind.direction.scale_8 == 3 and .pressure.h_pa == 1013 and .pressure.mm_hg_atm > 759 and .pressure.in_hg > 29.9 and .description.full == "Переменная облачность" and .icon == "wmo-2" and (.icon | type) == "string"' "$TMP/now.json" >/dev/null
assert_current_contract "$TMP/now.json"
# Provider arithmetic is rounded before it reaches QML. This avoids exposing
# the long binary-float tail produced by converting hPa to mmHg and keeps wind
# units at a readable one-decimal precision.
WEATHER_WIND_SPEED=8.56 WEATHER_PRESSURE_MSL=1039.48 WEATHER_CACHE_TTL=0 \
    "$ROOT/scripts/weather" now --provider openmeteo --latitude 55.76 --longitude 30 \
    > "$TMP/rounded-values.json"
jq -e '.wind.speed.m_s == 8.6 and .wind.speed.km_h == 30.8 and .wind.speed.mi_h == 19.1 and .pressure.h_pa == 1039.5 and .pressure.mm_hg_atm == 779.7 and .pressure.in_hg == 30.7' \
    "$TMP/rounded-values.json" >/dev/null
# Open-Meteo wind direction is normalized to the exact 0..8 compass scale
# consumed by Weather Now and Dashboard. Verify all eight sectors, wraparound,
# and calm wind independently of the raw degree value.
wind_degrees=(0 45 90 135 180 225 270 315 360)
wind_scales=(1 2 3 4 5 6 7 8 1)
for index in "${!wind_degrees[@]}"; do
    latitude="$(awk -v i="$index" 'BEGIN { printf "50.%02d", i + 10 }')"
    WEATHER_WIND_DIRECTION="${wind_degrees[$index]}" WEATHER_WIND_SPEED=3.6 WEATHER_CACHE_TTL=0 \
        "$ROOT/scripts/weather" now --provider openmeteo --latitude "$latitude" --longitude 30 \
        > "$TMP/wind-${index}.json"
    jq -e --argjson expected "${wind_scales[$index]}" \
        '.wind.direction.scale_8 == $expected and (.wind.direction.degree | type) == "number"' \
        "$TMP/wind-${index}.json" >/dev/null
done
latitude=51.99
WEATHER_WIND_DIRECTION=270 WEATHER_WIND_SPEED=0.2 WEATHER_CACHE_TTL=0 \
    "$ROOT/scripts/weather" now --provider openmeteo --latitude "$latitude" --longitude 30 \
    > "$TMP/wind-calm.json"
jq -e '.wind.direction.scale_8 == 0 and .wind.speed.m_s == 0.2' "$TMP/wind-calm.json" >/dev/null
WEATHER_CACHE_TTL=0 "$ROOT/scripts/weather" day --provider openmeteo --latitude 55.75 --longitude 37.62 > "$TMP/day.json"
jq -e 'length == 2 and .[0].source == "Open-Meteo" and .[0].date.unix == 1800000000 and .[0].temperature.air.C == 12 and .[0].description.full == "Преимущественно ясно" and .[0].icon == "wmo-1" and .[1].temperature.air.C == 13' "$TMP/day.json" >/dev/null
assert_hourly_contract "$TMP/day.json"
WEATHER_CACHE_TTL=0 "$ROOT/scripts/weather" week --provider openmeteo --latitude 55.75 --longitude 37.62 > "$TMP/week.json"
jq -e 'length == 2 and .[0].source == "Open-Meteo" and .[0].date.unix == 1800000000 and .[0].temperature.air.max.C == 15 and .[0].temperature.air.min.C == 7 and .[0].description.full == "Слабый дождь" and .[0].icon == "wmo-61" and .[1].icon == "wmo-0"' "$TMP/week.json" >/dev/null
assert_daily_contract "$TMP/week.json"
[[ "$(grep -c '^openmeteo-' "$WEATHER_MOCK_LOG")" -eq 14 ]]
! grep -q '^gismeteo$\|^gismeteo-success$' "$WEATHER_MOCK_LOG"

# Invalid WMO values, mismatched hourly arrays and inverted daily ranges must
# fail parsing instead of publishing/cache-writing partial or misleading data.
rm -f "$TMP/cache/weather/now_om_55_75_37_62_.json" "$TMP/cache/weather/now_om_55_75_37_62_.json.attempt"
if WEATHER_INVALID_OPENMETEO=true WEATHER_CACHE_TTL=0 \
    "$ROOT/scripts/weather" now --provider openmeteo --latitude 55.75 --longitude 37.62 > "$TMP/invalid-wmo.json" 2>/dev/null; then
    echo 'Open-Meteo parser accepted an unknown WMO weather code' >&2
    exit 1
fi
[[ ! -s "$TMP/invalid-wmo.json" ]]
rm -f "$TMP/cache/weather/day_om_55_75_37_62__days_2.json" "$TMP/cache/weather/day_om_55_75_37_62__days_2.json.attempt"
if WEATHER_MISMATCH_HOURLY=true WEATHER_CACHE_TTL=0 \
    "$ROOT/scripts/weather" day --provider openmeteo --latitude 55.75 --longitude 37.62 > "$TMP/mismatched-hourly.json" 2>/dev/null; then
    echo 'Open-Meteo parser accepted mismatched hourly array lengths' >&2
    exit 1
fi
[[ ! -s "$TMP/mismatched-hourly.json" ]]
rm -f "$TMP/cache/weather/week_om_55_75_37_62__days_5.json" "$TMP/cache/weather/week_om_55_75_37_62__days_5.json.attempt"
if WEATHER_INVALID_DAILY_RANGE=true WEATHER_CACHE_TTL=0 \
    "$ROOT/scripts/weather" week --provider openmeteo --latitude 55.75 --longitude 37.62 > "$TMP/inverted-daily.json" 2>/dev/null; then
    echo 'Open-Meteo parser accepted a daily minimum higher than its maximum' >&2
    exit 1
fi
[[ ! -s "$TMP/inverted-daily.json" ]]

# Auto mode keeps Gismeteo first and calls Open-Meteo only after the primary
# request fails. It also works without a token when a valid location is set.
: > "$WEATHER_MOCK_LOG"
WEATHER_CACHE_TTL=0 "$ROOT/scripts/weather" now --provider auto --latitude 55.75 --longitude 37.62 > "$TMP/auto.json"
jq -e '.source == "Open-Meteo" and .temperature.air.C == 12.5' "$TMP/auto.json" >/dev/null
[[ "$(grep -c '^gismeteo$' "$WEATHER_MOCK_LOG")" -eq 1 ]]
[[ "$(grep -c '^openmeteo-current$' "$WEATHER_MOCK_LOG")" -eq 1 ]]

printf '%s\n' '{}' > "$TMP/config/secrets.json"
rm -f "$TMP/cache/weather/now_om_55_75_37_62_.json" "$TMP/cache/weather/now_om_55_75_37_62_.json.auto.attempt"
WEATHER_CACHE_TTL=0 "$ROOT/scripts/weather" now --provider auto --latitude 55.75 --longitude 37.62 > "$TMP/no-token.json"
jq -e '.source == "Open-Meteo" and .temperature.air.C == 12.5' "$TMP/no-token.json" >/dev/null
! grep -q '^gismeteo$' "$WEATHER_MOCK_LOG"

# Explicit provider selection is strict: a failure in Open-Meteo does not
# silently switch to Gismeteo, and Gismeteo without a token does not use OM data.
rm -f "$TMP/cache/weather/now_om_55_75_37_62_.json" "$TMP/cache/weather/now_.json"
if WEATHER_FAIL_OPENMETEO=true WEATHER_CACHE_TTL=0 \
    "$ROOT/scripts/weather" now --provider openmeteo --latitude 55.75 --longitude 37.62 > "$TMP/openmeteo-fail.json" 2>/dev/null; then
    echo 'explicit Open-Meteo mode must not silently switch providers on failure' >&2
    exit 1
fi
if "$ROOT/scripts/weather" now --provider gismeteo > "$TMP/gismeteo-no-token.json" 2>/dev/null; then
    echo 'explicit Gismeteo mode must require a token' >&2
    exit 1
fi

# The Auto stale-if-both-fail path prefers the newest valid cache, while strict
# provider modes only reuse their own last usable data.
printf '%s\n' '{"weatherToken":"test-token"}' > "$TMP/config/secrets.json"
printf '%s\n' '{"temperature":{"air":{"C":19}}}' > "$TMP/cache/weather/now_.json"
touch -d '10 minutes ago' "$TMP/cache/weather/now_.json"
printf '%s\n' '{"source":"Open-Meteo","temperature":{"air":{"C":12}}}' > "$TMP/cache/weather/now_om_55_75_37_62_.json"
touch "$TMP/cache/weather/now_om_55_75_37_62_.json"
WEATHER_FAIL_OPENMETEO=true WEATHER_CACHE_TTL=0 \
    "$ROOT/scripts/weather" now --provider auto --latitude 55.75 --longitude 37.62 > "$TMP/auto-stale.json"
jq -e '.source == "Open-Meteo" and .temperature.air.C == 12' "$TMP/auto-stale.json" >/dev/null
WEATHER_FAIL_OPENMETEO=true WEATHER_CACHE_TTL=0 \
    "$ROOT/scripts/weather" now --provider openmeteo --latitude 55.75 --longitude 37.62 > "$TMP/om-stale.json"
jq -e '.source == "Open-Meteo" and .temperature.air.C == 12' "$TMP/om-stale.json" >/dev/null

# Gismeteo recovery still wins over an existing fresh Auto backup cache once
# the primary cache expires.
printf '%s\n' '{"weatherToken":"test-token"}' > "$TMP/config/secrets.json"
printf '%s\n' '{"temperature":{"air":{"C":18}}}' > "$TMP/cache/weather/now_.json"
touch -d '10 minutes ago' "$TMP/cache/weather/now_.json"
printf '%s\n' '{"source":"Open-Meteo","temperature":{"air":{"C":12}}}' > "$TMP/cache/weather/now_om_55_75_37_62_.json"
touch "$TMP/cache/weather/now_om_55_75_37_62_.json"
rm -f "$TMP/cache/weather/now_om_55_75_37_62_.json.auto.attempt"
: > "$WEATHER_MOCK_LOG"
WEATHER_GISMETEO_RECOVER=true WEATHER_CACHE_TTL=300 \
    "$ROOT/scripts/weather" now --provider auto --latitude 55.75 --longitude 37.62 > "$TMP/primary-recovered.json"
jq -e '.temperature.air.C == 21' "$TMP/primary-recovered.json" >/dev/null
[[ "$(grep -c '^gismeteo-success$' "$WEATHER_MOCK_LOG")" -eq 1 ]]
! grep -q '^openmeteo-' "$WEATHER_MOCK_LOG"

# Changing coordinates never reuses a previous Open-Meteo payload.
rm -f "$TMP/cache/weather/now_.json" "$TMP/cache/weather/now_om_55_75_37_62_.json" "$TMP/cache/weather/now_om_56_37_62_.json"
if WEATHER_FAIL_OPENMETEO=true WEATHER_CACHE_TTL=0 \
    "$ROOT/scripts/weather" now --provider openmeteo --latitude 56 --longitude 37.62 > "$TMP/wrong-location.json" 2>/dev/null; then
    echo 'Open-Meteo cache from a different coordinate pair must not be reused' >&2
    exit 1
fi
[[ ! -s "$TMP/wrong-location.json" ]]

# Stopping the weather worker while Open-Meteo is pending must reap its curl child.
rm -f "$TMP/WEATHER_OPENMETEO_PID" "$TMP/cache/weather/now_om_55_75_37_62_.json" "$TMP/cache/weather/now_om_55_75_37_62_.json.attempt"
WEATHER_HANG_OPENMETEO=true WEATHER_OPENMETEO_PID_FILE="$TMP/WEATHER_OPENMETEO_PID" \
    WEATHER_CACHE_TTL=0 "$ROOT/scripts/weather" now --provider openmeteo --latitude 55.75 --longitude 37.62 > "$TMP/cancelled.json" 2> "$TMP/cancelled.err" &
weather_pid=$!
for _ in $(seq 1 100); do
    [[ -s "$TMP/WEATHER_OPENMETEO_PID" ]] && break
    sleep 0.05
done
[[ -s "$TMP/WEATHER_OPENMETEO_PID" ]] || { echo 'Open-Meteo curl never reached the pending state' >&2; kill "$weather_pid" 2>/dev/null || true; exit 1; }
curl_pid="$(<"$TMP/WEATHER_OPENMETEO_PID")"
kill -TERM "$weather_pid"
set +e
wait "$weather_pid"
weather_status=$?
set -e
[[ "$weather_status" -ne 0 ]] || { echo 'stopped weather worker unexpectedly returned success' >&2; exit 1; }
if kill -0 "$curl_pid" 2>/dev/null; then
    echo 'Open-Meteo curl child survived weather service shutdown' >&2
    kill -KILL "$curl_pid" 2>/dev/null || true
    exit 1
fi

# Open-Meteo and Auto require explicit valid coordinates. Gismeteo does not.
if "$ROOT/scripts/weather" now --provider openmeteo --latitude 0 --longitude 0 > /dev/null 2>&1; then
    echo 'Open-Meteo mode must reject the unconfigured (0, 0) location' >&2
    exit 1
fi
if "$ROOT/scripts/weather" now --provider auto --latitude 91 --longitude 37.62 > /dev/null 2>&1; then
    echo 'Auto mode must reject an out-of-range latitude' >&2
    exit 1
fi
if "$ROOT/scripts/weather" now --provider unknown > /dev/null 2>&1; then
    echo 'unsupported weather provider must be rejected' >&2
    exit 1
fi

# Each displayed surface keeps a minimal linked attribution marker, without
# adding a provider/license text footer to the weather values.
WEATHER_LIST="$ROOT/components/WeatherList.qml"
WEATHER_NOW="$ROOT/components/WeatherNow.qml"
WEATHER_ATTRIBUTION="$ROOT/components/WeatherAttributionLink.qml"
grep -Fq 'WeatherAttributionLink {' "$WEATHER_LIST"
grep -Fq 'available: root.entriesUseOpenMeteo(root.entries)' "$WEATHER_LIST"
grep -Fq 'available: root.hasData && String(root.weather && root.weather.source || "") === "Open-Meteo"' "$WEATHER_NOW"
grep -Fq 'SettingsPrimitives.SettingsToolTip {' "$WEATHER_ATTRIBUTION"
grep -Fq 'text: "Погодные данные Open-Meteo.com' "$WEATHER_ATTRIBUTION"
grep -Fq 'https://open-meteo.com/en/license' "$WEATHER_ATTRIBUTION"
if grep -Fq 'Источник: Open-Meteo' "$WEATHER_NOW" "$WEATHER_LIST"; then
    echo 'visible weather provider footer must stay removed' >&2
    exit 1
fi
printf 'Weather Open-Meteo display precision, compact attribution link and widget integration: OK\n'

echo 'Weather provider selection: strict Gismeteo/Open-Meteo modes, Gismeteo-first Auto failover, coordinate-isolated caches and graceful worker shutdown: OK'

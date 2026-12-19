#!/bin/bash

weather_openmeteo_fetch_into() {
    local output_name="$1"
    local latitude="$2"
    local longitude="$3"
    local endpoint_type="$4"
    local url="" response="" normalized_payload="" curl_status=0

    case "$endpoint_type" in
        current)
            url="https://api.open-meteo.com/v1/forecast?latitude=${latitude}&longitude=${longitude}&current=temperature_2m,apparent_temperature,weather_code,wind_speed_10m,wind_direction_10m,pressure_msl&timezone=auto&timeformat=unixtime&temperature_unit=celsius&wind_speed_unit=ms"
            ;;
        forecast)
            url="https://api.open-meteo.com/v1/forecast?latitude=${latitude}&longitude=${longitude}&hourly=temperature_2m,weather_code&forecast_days=2&timezone=auto&timeformat=unixtime&temperature_unit=celsius&wind_speed_unit=ms"
            ;;
        forecast/aggregate)
            url="https://api.open-meteo.com/v1/forecast?latitude=${latitude}&longitude=${longitude}&daily=weather_code,temperature_2m_max,temperature_2m_min&forecast_days=5&timezone=auto&timeformat=unixtime&temperature_unit=celsius&wind_speed_unit=ms"
            ;;
        *)
            echo "weather: unsupported Open-Meteo endpoint type: $endpoint_type" >&2
            return 1
            ;;
    esac

    # Use the same worker-owned fetch slots as Gismeteo. If Quickshell stops
    # this service while Open-Meteo is pending, the worker EXIT trap terminates
    # and reaps curl before releasing the per-endpoint lock.
    WEATHER_FETCH_DIR="$(mktemp -d "${TMPDIR:-/tmp}/qsw-weather.XXXXXX")" || return 1
    WEATHER_FETCH_PAYLOAD_FILE="$WEATHER_FETCH_DIR/payload"
    curl -sfS \
        --connect-timeout "$WEATHER_CURL_CONNECT_TIMEOUT" \
        --max-time "$WEATHER_CURL_MAX_TIME" \
        --max-filesize 4194304 \
        "$url" > "$WEATHER_FETCH_PAYLOAD_FILE" &
    WEATHER_FETCH_CURL_PID=$!
    wait "$WEATHER_FETCH_CURL_PID"
    curl_status=$?
    WEATHER_FETCH_CURL_PID=""
    (( curl_status == 0 )) || return 1
    response=$(<"$WEATHER_FETCH_PAYLOAD_FILE") || return 1

    # Normalize every provider at its boundary. These are the fields the
    # existing Gismeteo-backed UI consumes; QML must not branch on provider:
    #   current: source, date.unix, temperature.air/comfort.C, wind.speed.m_s,
    #            wind.direction.degree/scale_8, pressure.h_pa/mm_hg_atm/in_hg,
    #            description.full, icon (string)
    #   hourly:  source, date.unix, temperature.air.C, description.full, icon
    #   daily:   source, date.unix, temperature.air.max/min.C, description.full, icon
    # Open-Meteo returns WMO integer weather codes, Celsius, m/s, sea-level
    # pressure in hPa and Unix seconds because the request selects these units.
    local common_filter='
        def valid_wmo:
            . as $code
            | type == "number" and floor == $code
            and ([0,1,2,3,45,48,51,53,55,56,57,61,63,65,66,67,71,73,75,77,80,81,82,85,86,95,96,99] | index($code) != null);
        def valid_epoch:
            type == "number" and . > 0 and floor == . and . <= 8640000000000;
        def valid_temperature:
            type == "number" and . >= -100 and . <= 100;
        def description($code):
            if $code == 0 then "Ясно"
            elif $code == 1 then "Преимущественно ясно"
            elif $code == 2 then "Переменная облачность"
            elif $code == 3 then "Пасмурно"
            elif $code == 45 then "Туман"
            elif $code == 48 then "Туман с изморозью"
            elif $code == 51 then "Слабая морось"
            elif $code == 53 then "Умеренная морось"
            elif $code == 55 then "Сильная морось"
            elif $code == 56 then "Слабая ледяная морось"
            elif $code == 57 then "Сильная ледяная морось"
            elif $code == 61 then "Слабый дождь"
            elif $code == 63 then "Умеренный дождь"
            elif $code == 65 then "Сильный дождь"
            elif $code == 66 then "Слабый ледяной дождь"
            elif $code == 67 then "Сильный ледяной дождь"
            elif $code == 71 then "Слабый снег"
            elif $code == 73 then "Умеренный снег"
            elif $code == 75 then "Сильный снег"
            elif $code == 77 then "Снежные зёрна"
            elif $code == 80 then "Небольшой ливневый дождь"
            elif $code == 81 then "Умеренный ливневый дождь"
            elif $code == 82 then "Сильный ливневый дождь"
            elif $code == 85 then "Небольшой снегопад"
            elif $code == 86 then "Сильный снегопад"
            elif $code == 95 then "Гроза"
            elif $code == 96 then "Гроза с небольшим градом"
            elif $code == 99 then "Гроза с сильным градом"
            else "Погодные условия" end;
        def icon($code): "wmo-" + ($code | tostring);
        def compass($degrees; $speed):
            if $speed < 0.5 then 0
            else (((((if $degrees == 360 then 0 else $degrees end) + 22.5) / 45) | floor) % 8) + 1 end;
    '

    case "$endpoint_type" in
        current)
            normalized_payload=$(jq -ce "$common_filter"'
                .current as $c
                | select(($c | type) == "object")
                | select(($c.time | valid_epoch)
                    and ($c.temperature_2m | valid_temperature)
                    and ($c.apparent_temperature | valid_temperature)
                    and ($c.weather_code | valid_wmo)
                    and (($c.wind_speed_10m | type) == "number" and $c.wind_speed_10m >= 0 and $c.wind_speed_10m <= 150)
                    and (($c.wind_direction_10m | type) == "number" and $c.wind_direction_10m >= 0 and $c.wind_direction_10m <= 360)
                    and (($c.pressure_msl | type) == "number" and $c.pressure_msl > 0 and $c.pressure_msl <= 2000))
                | {
                    source: "Open-Meteo",
                    date: { unix: $c.time },
                    temperature: {
                        air: { C: $c.temperature_2m },
                        comfort: { C: $c.apparent_temperature }
                    },
                    wind: {
                        speed: {
                            m_s: ((($c.wind_speed_10m * 10) | round) / 10),
                            km_h: (((($c.wind_speed_10m * 3.6) * 10) | round) / 10),
                            mi_h: (((($c.wind_speed_10m * 2.2369362920544) * 10) | round) / 10)
                        },
                        direction: {
                            degree: $c.wind_direction_10m,
                            scale_8: compass($c.wind_direction_10m; $c.wind_speed_10m)
                        }
                    },
                    pressure: {
                        h_pa: ((($c.pressure_msl * 10) | round) / 10),
                        mm_hg_atm: (((($c.pressure_msl * 0.750061683) * 10) | round) / 10),
                        in_hg: (((($c.pressure_msl * 0.0295299830714) * 100) | round) / 100)
                    },
                    description: { full: description($c.weather_code) },
                    icon: icon($c.weather_code)
                }
            ' <<< "$response") || return 1
            ;;
        forecast)
            normalized_payload=$(jq -ce "$common_filter"'
                .hourly as $h
                | select(($h | type) == "object"
                    and ($h.time | type) == "array"
                    and ($h.temperature_2m | type) == "array"
                    and ($h.weather_code | type) == "array")
                | ($h.time | length) as $length
                | select($length > 0
                    and ($h.temperature_2m | length) == $length
                    and ($h.weather_code | length) == $length
                    and all($h.time[]; valid_epoch)
                    and all($h.temperature_2m[]; valid_temperature)
                    and all($h.weather_code[]; valid_wmo))
                | [range(0; $length) as $i
                    | {
                        source: "Open-Meteo",
                        date: { unix: $h.time[$i] },
                        temperature: { air: { C: $h.temperature_2m[$i] } },
                        description: { full: description($h.weather_code[$i]) },
                        icon: icon($h.weather_code[$i])
                    }
                ]
            ' <<< "$response") || return 1
            ;;
        forecast/aggregate)
            normalized_payload=$(jq -ce "$common_filter"'
                .daily as $d
                | select(($d | type) == "object"
                    and ($d.time | type) == "array"
                    and ($d.temperature_2m_max | type) == "array"
                    and ($d.temperature_2m_min | type) == "array"
                    and ($d.weather_code | type) == "array")
                | ($d.time | length) as $length
                | select($length > 0
                    and ($d.temperature_2m_max | length) == $length
                    and ($d.temperature_2m_min | length) == $length
                    and ($d.weather_code | length) == $length
                    and all($d.time[]; valid_epoch)
                    and all($d.temperature_2m_max[]; valid_temperature)
                    and all($d.temperature_2m_min[]; valid_temperature)
                    and all($d.weather_code[]; valid_wmo)
                    and ([range(0; $length) as $i | $d.temperature_2m_min[$i] <= $d.temperature_2m_max[$i]] | all))
                | [range(0; $length) as $i
                    | {
                        source: "Open-Meteo",
                        date: { unix: $d.time[$i] },
                        temperature: {
                            air: {
                                max: { C: $d.temperature_2m_max[$i] },
                                min: { C: $d.temperature_2m_min[$i] }
                            }
                        },
                        description: { full: description($d.weather_code[$i]) },
                        icon: icon($d.weather_code[$i])
                    }
                ]
            ' <<< "$response") || return 1
            ;;
    esac

    printf -v "$output_name" '%s' "$normalized_payload"
}

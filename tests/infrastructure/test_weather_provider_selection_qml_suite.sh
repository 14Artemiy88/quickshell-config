#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/weather/now_metadata.qml"
SETTINGS="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
SERVICE="$ROOT/services/Weather.qml"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$SETTINGS" && -s "$SERVICE" && -s "$SCHEMA" ]] || {
    echo 'Weather provider selection QML suite resources are missing' >&2
    exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 7 ]] || {
    echo 'Weather metadata/provider QML suite must contain seven cases' >&2
    exit 1
}
grep -Fq 'Test.finish("weather-now-metadata", 7)' "$SUITE" || {
    echo 'Weather metadata/provider QML suite result marker is incorrect' >&2
    exit 1
}
grep -Fq 'weather provider selection and explicit Open-Meteo coordinates normalize and persist' "$SUITE" || {
    echo 'Weather provider selector QML scenario is missing' >&2
    exit 1
}
grep -Fq 'model: ["Gismeteo", "Open-Meteo", "Автоматически"]' "$SETTINGS" || {
    echo 'Weather settings do not expose all three data-source modes' >&2
    exit 1
}
grep -Fq 'function commandOptions(forceApi)' "$SERVICE" || {
    echo 'Weather service does not pass the selected source to its worker' >&2
    exit 1
}
grep -Fq 'delete p.weatherFallbackEnabled' "$SCHEMA" || {
    echo 'Weather schema does not remove the obsolete fallback flag after migration' >&2
    exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'Weather provider selection QML suite delimiters'
qsw_assert_delimiter_balance "$SETTINGS" 'Weather settings section delimiters'
qsw_assert_delimiter_balance "$SERVICE" 'Weather service delimiters'
bash -n "$RUNNER"

registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_weather_provider_selection_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Weather provider selection QML suite must be registered exactly once' >&2
    exit 1
}

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || {
        printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2
        exit 1
    }
    printf 'SKIP: Weather provider selection QML suite not executed: %s\n' "$binary"
fi
printf 'Weather provider selection QML suite: seven scenarios and provider/icon-color contracts guarded: OK\n'

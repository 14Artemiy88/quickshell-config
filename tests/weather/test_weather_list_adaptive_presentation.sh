#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LIST="$ROOT/components/WeatherList.qml"
ITEM="$ROOT/components/WeatherForecastItem.qml"
fail() { echo "Weather list adaptive presentation: FAIL: $*" >&2; exit 1; }

grep -Fq 'presentationMode: root.presentationMode' "$LIST" || fail "WeatherList must pass the host presentation mode to each forecast item"
grep -Fq 'property string presentationMode: "regular"' "$ITEM" || fail "forecast item must default to the unchanged regular presentation"
grep -Fq 'if (root.presentationMode === "regular") return 1.0' "$ITEM" || fail "regular presentation must keep the original scale"
grep -Fq 'const widthScale = root.width / root.referenceSlotWidth' "$ITEM" || fail "responsive scale must use the actual per-slot width"
grep -Fq 'const maximum = root.presentationMode === "wide" ? 1.2 : 1.0' "$ITEM" || fail "wide mode must have a bounded enlargement while compact never enlarges"
grep -Fq 'elide: root.presentationMode === "compact" ? Text.ElideRight : Text.ElideNone' "$ITEM" || fail "compact day labels must avoid overflowing narrow slots"
grep -Fq 'effectiveHighTemperatureX: Math.round(Config.weatherDailyHighTempX * root.presentationScale)' "$ITEM" || fail "daily high-temperature X must remain user-adjustable and scale with compact/wide presentation"
grep -Fq 'effectiveLowTemperatureX: Math.round(Config.weatherDailyLowTempX * root.presentationScale)' "$ITEM" || fail "daily low-temperature X must remain user-adjustable and scale with compact/wide presentation"
grep -Fq 'elide: Text.ElideNone' "$ITEM" || fail "daily temperature values must not be elided in compact slots"
grep -Fq 'root.presentationMode === "regular"' "$ITEM" || fail "legacy icon width must be preserved in regular mode"
# Keep the existing transient count, saved count, and morph behavior untouched.
grep -Fq 'property int temporaryHourlyCount: -1' "$LIST" || fail "transient hourly count state was removed"
grep -Fq 'temporaryHourlyCount = next === Config.weatherHourlyCount ? -1 : next' "$LIST" || fail "hourly wheel must still clear its override at the saved count"
grep -Fq 'progress: forecastSlot.slotActive ? 1 : 0' "$LIST" || fail "hourly slot morph behavior was removed"
grep -Fq 'acceptedButtons: Qt.NoButton' "$LIST" || fail "hourly wheel handler must not consume mouse buttons"


source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$LIST" 'WeatherList QML delimiter balance'
qsw_assert_delimiter_balance "$ITEM" 'WeatherForecastItem QML delimiter balance'
qsw_assert_count "$ITEM" 'WeatherIcon {' 1 'forecast icon uses the direct shared monochrome SVG component'
qsw_assert_count "$ITEM" 'MorphGeometry {' 2 'high/low temperature MorphGeometry nodes remain'
printf 'Weather list adaptive presentation bindings and QML delimiter structure: OK\n'

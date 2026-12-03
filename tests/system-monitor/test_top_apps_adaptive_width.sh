#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "Top Apps adaptive width: FAIL: $*" >&2; exit 1; }
widget="$ROOT/components/TopApps.qml"
shell="$ROOT/shell.qml"

# The actual host width must follow saved geometry; no configured bar can force
# the transparent surface to stay wider than the user-selected frame.
grep -Fq 'contentWidth: Settings.geometry.topAppsCpu[2]' "$shell" || fail "CPU Top Apps host width is not tied to saved geometry"
grep -Fq 'contentWidth: Settings.geometry.topAppsRam[2]' "$shell" || fail "RAM Top Apps host width is not tied to saved geometry"
if grep -Fq 'requiredContentWidth' "$widget" "$shell"; then fail "legacy host-width floor remains"; fi

grep -Fq 'readonly property real widthBudget:' "$widget" || fail "host width budget is not forwarded"
grep -Fq 'readonly property int layoutRowWidth: Math.max(1, root.layoutContentWidth - 20)' "$widget" || fail "row width is not derived from live host width"
grep -Fq 'readonly property int effectiveValueColumnWidth:' "$widget" || fail "value column does not adapt to narrow widths"
grep -Fq 'readonly property int effectiveBarStartX:' "$widget" || fail "bar start is not clamped to the available row"
grep -Fq 'readonly property int effectiveBarWidth:' "$widget" || fail "bar width is not constrained to remaining space"
grep -Fq 'visible: Config.topAppsShowBars && root.effectiveBarWidth > 0' "$widget" || fail "bar is not hidden when no safe width remains"
grep -Fq 'x: root.layoutRowWidth - width' "$widget" || fail "value column is not anchored to the live row width"

# Reproduce the same integer geometry constraints without a JavaScript runtime.
layout() {
    local width="$1" configured_x=103 configured_bar=115 value_width=72
    local row gap value_cap value min_bar max_start start bar value_start
    row=$((width - 20)); (( row < 1 )) && row=1
    gap=$(((row * 2 + 50) / 100)) # round(row * 0.02)
    (( gap < 2 )) && gap=2
    (( gap > 5 )) && gap=5
    value_cap=$((row * 34 / 100))
    (( value_cap < 28 )) && value_cap=28
    value="$value_width"
    (( value > row )) && value="$row"
    (( value > value_cap )) && value="$value_cap"
    (( value < 1 )) && value=1
    min_bar=$((row / 10))
    (( min_bar < 1 )) && min_bar=1
    (( min_bar > 18 )) && min_bar=18
    max_start=$((row - value - gap - min_bar))
    (( max_start < 0 )) && max_start=0
    start="$configured_x"
    (( start < 0 )) && start=0
    (( start > max_start )) && start="$max_start"
    bar=$((row - value - gap - start))
    (( bar > configured_bar )) && bar="$configured_bar"
    (( bar < 0 )) && bar=0
    value_start=$((row - value))
    LAYOUT_ROW="$row" LAYOUT_GAP="$gap" LAYOUT_START="$start" LAYOUT_BAR="$bar" LAYOUT_VALUE_START="$value_start" LAYOUT_VALUE="$value"
}
for width in 315 260 240 239 230 220 200 180 160 120 80; do
    layout "$width"
    (( LAYOUT_START + LAYOUT_BAR <= LAYOUT_VALUE_START - LAYOUT_GAP )) || fail "bar/value gap at $width"
    (( LAYOUT_VALUE_START + LAYOUT_VALUE <= LAYOUT_ROW )) || fail "value row bound at $width"
done
layout 315
[[ "$LAYOUT_BAR" -eq 115 ]] || fail 'default 315px width must retain the configured 115px bar'
layout 240
bar_240="$LAYOUT_BAR"
(( bar_240 < 115 )) || fail 'bar must shrink below the configured width at 240px'
layout 200
(( LAYOUT_BAR < bar_240 )) || fail 'bar must continue shrinking at 200px'

echo 'Top Apps adaptive width: OK'

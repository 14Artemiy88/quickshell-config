#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASHBOARD="$ROOT/components/Dashboard.qml"
START='// Compact wide System:'
END='// Compact wide Network:'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'visible: !infoCard.expanded && infoCard.wideLead && infoCard.cardId === "system"' 'compact wide System visibility'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'RowLayout {
                    visible: infoCard.topResourceAppText !== ""' 'top app independent row'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'text: infoCard.topResourceAppLabel + " ·"' 'resource category separate text'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'text: infoCard.topResourceAppName' 'top app name text'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'Layout.minimumWidth: 0' 'top app minimum width'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'elide: Text.ElideRight' 'top app name may elide'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'visible: infoCard.topResourceAppProcessCount !== ""' 'process count optional slot'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'text: infoCard.topResourceAppProcessCount' 'process count text'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'visible: infoCard.topResourceAppValue !== ""' 'resource value visibility'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'text: infoCard.topResourceAppValue' 'resource value text'
qsw_assert_section_not_contains "$DASHBOARD" "$START" "$END" 'text: infoCard.topResourceAppLabel + " · " + infoCard.topResourceAppName' 'top app summary is not flattened into one text item'
qsw_assert_section_contains "$DASHBOARD" 'function accessibleDetails()' 'onActiveFocusChanged:' 'infoCard.topResourceAppAccessibleText !== ""' 'top app accessibility availability'
qsw_assert_section_contains "$DASHBOARD" 'function accessibleDetails()' 'onActiveFocusChanged:' 'details.push(infoCard.topResourceAppAccessibleText)' 'complete top app accessible description'
qsw_assert_not_contains "$DASHBOARD" 'Process {' 'top app display adds no independent polling process'
printf 'Dashboard wide compact System top app value: OK\n'

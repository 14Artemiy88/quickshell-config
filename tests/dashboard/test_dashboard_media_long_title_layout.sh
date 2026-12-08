#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

DASH="$ROOT/components/Dashboard.qml"
SUITE="$ROOT/tests/qml/dashboard/layout_geometry.qml"
CHECK="$ROOT/CHECK.sh"

COMPACT_START='// Compact wide Media:'
COMPACT_END='// Wide System lead:'
for fragment in \
    'Layout.minimumWidth: 0' \
    'Layout.minimumWidth: 36' \
    'wrapMode: Text.WrapAtWordBoundaryOrAnywhere' \
    'text: infoCard.primaryText' \
    'text: infoCard.mediaRemainingTime'; do
    qsw_assert_section_contains "$DASH" "$COMPACT_START" "$COMPACT_END" "$fragment" "Compact wide Media: $fragment"
done
qsw_assert_section_count "$DASH" "$COMPACT_START" "$COMPACT_END" 'Layout.minimumWidth: 0' 8
qsw_assert_section_count "$DASH" "$COMPACT_START" "$COMPACT_END" 'wrapMode: Text.WrapAtWordBoundaryOrAnywhere' 3

EXPANDED_START='// Wide Media lead separates track identity'
EXPANDED_END='HoverHandler {'
for fragment in \
    'Layout.minimumWidth: 0' \
    'Layout.minimumWidth: 36' \
    'wrapMode: Text.WrapAtWordBoundaryOrAnywhere' \
    'text: infoCard.primaryText' \
    'id: wideMediaSeekTrack'; do
    qsw_assert_section_contains "$DASH" "$EXPANDED_START" "$EXPANDED_END" "$fragment" "Expanded Media: $fragment"
done
qsw_assert_section_count "$DASH" "$EXPANDED_START" "$EXPANDED_END" 'Layout.minimumWidth: 0' 7
qsw_assert_section_count "$DASH" "$EXPANDED_START" "$EXPANDED_END" 'wrapMode: Text.WrapAtWordBoundaryOrAnywhere' 3

qsw_assert_contains "$SUITE" 'Dashboard Media progress remains bounded beside long track metadata' 'layout geometry suite covers long track titles'
qsw_assert_contains "$SUITE" 'dashboard-layout-geometry", 7' 'layout geometry suite registers the additional case'
qsw_assert_contains "$CHECK" 'run_test "$ROOT/tests/dashboard/test_dashboard_media_long_title_layout.sh"' 'long-title media layout test is registered'
qsw_assert_delimiter_balance "$DASH" 'Dashboard QML delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Dashboard layout geometry QML delimiters'
printf 'Dashboard Media long-title wrapping and bounded progress layout: PASS\n'

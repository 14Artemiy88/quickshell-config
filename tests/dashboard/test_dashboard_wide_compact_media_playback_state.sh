#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASHBOARD="$ROOT/components/Dashboard.qml"
qsw_assert_section_contains "$DASHBOARD" 'readonly property string mediaPlaybackState: {' 'readonly property int mediaProgressPercent:' 'if (status === "\uF04C") return "playing"' 'playing state mapper'
qsw_assert_section_contains "$DASHBOARD" 'readonly property string mediaPlaybackState: {' 'readonly property int mediaProgressPercent:' 'if (status === "\uF04B") return "paused"' 'paused state mapper'
qsw_assert_section_contains "$DASHBOARD" 'readonly property string mediaPlaybackState: {' 'readonly property int mediaProgressPercent:' 'return "unknown"' 'unknown state mapper'
qsw_assert_regex_count "$DASHBOARD" 'mediaPlaybackState: (horizontalLeadSlot\.modelData|modelData)\.id === "media" && Settings\.player \? root\.mediaPlaybackState : "unknown"' 4 'all four InfoCard delegate paths propagate playback state'
qsw_assert_contains "$DASHBOARD" 'property string mediaPlaybackState: "unknown"' 'InfoCard defaults to unknown'
qsw_assert_section_contains "$DASHBOARD" '// Compact wide Media:' '// Wide System lead:' '!infoCard.expanded && infoCard.wideLead && infoCard.cardId === "media"' 'badge restricted to compact wide-lead Media'
qsw_assert_section_contains "$DASHBOARD" '// Compact wide Media:' '// Wide System lead:' 'infoCard.mediaPlaybackState === "playing"' 'playing badge'
qsw_assert_section_contains "$DASHBOARD" '// Compact wide Media:' '// Wide System lead:' 'infoCard.mediaPlaybackState === "paused"' 'paused badge'
qsw_assert_section_contains "$DASHBOARD" '// Compact wide Media:' '// Wide System lead:' 'text: infoCard.mediaPlaybackState === "playing" ? "▶" : "Ⅱ"' 'play/pause glyphs'
qsw_assert_section_contains "$DASHBOARD" '// Compact wide Media:' '// Wide System lead:' 'visible: infoCard.mediaPlaybackState === "playing"' 'badge visible for playing state'
qsw_assert_section_contains "$DASHBOARD" '// Compact wide Media:' '// Wide System lead:' '|| infoCard.mediaPlaybackState === "paused"' 'badge visible for paused state'
qsw_assert_section_contains "$DASHBOARD" '// Compact wide Media:' '// Wide System lead:' 'anchors.right: parent.right' 'badge right anchor'
qsw_assert_section_contains "$DASHBOARD" '// Compact wide Media:' '// Wide System lead:' 'anchors.bottom: parent.bottom' 'badge bottom anchor'
qsw_assert_section_contains "$DASHBOARD" '// Compact wide Media:' '// Wide System lead:' 'width: 18' 'badge width'
qsw_assert_section_contains "$DASHBOARD" '// Compact wide Media:' '// Wide System lead:' 'height: 18' 'badge height'
qsw_assert_section_contains "$DASHBOARD" 'function accessibleDetails()' 'onActiveFocusChanged:' 'root.mediaPlaybackState === "paused"' 'paused accessible state'
qsw_assert_section_contains "$DASHBOARD" 'function accessibleDetails()' 'onActiveFocusChanged:' 'root.mediaPlaybackState === "playing"' 'playing accessible state'
qsw_assert_section_contains "$DASHBOARD" 'function accessibleDetails()' 'onActiveFocusChanged:' 'Источник не сообщает состояние воспроизведения' 'unknown accessible state'
qsw_assert_not_contains "$DASHBOARD" 'Process {' 'playback badge adds no polling process'
echo 'Dashboard compact wide Media playback state: OK'

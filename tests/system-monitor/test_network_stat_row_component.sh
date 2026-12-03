#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PARENT="$ROOT/components/NetworkStat.qml"
ROW="$ROOT/components/NetworkStatRow.qml"
source "$ROOT/tests/lib/assertions.sh"
for file in "$PARENT" "$ROW"; do test -f "$file"; done

qsw_assert_contains "$PARENT" 'NetworkStatRow {' 'shared NetworkStatRow is used'
qsw_assert_contains "$PARENT" 'glyph: Config.networkUploadIcon' 'upload glyph is configurable'
qsw_assert_contains "$PARENT" 'glyph: Config.networkDownloadIcon' 'download glyph is configurable'
qsw_assert_contains "$PARENT" 'iconOffsetY: Config.networkUploadIconOffsetY' 'upload icon has independent offset'
qsw_assert_contains "$PARENT" 'iconOffsetY: Config.networkDownloadIconOffsetY' 'download icon has independent offset'
qsw_assert_contains "$PARENT" 'accentColor: Config.networkUpload' 'upload color is independently wired'
qsw_assert_contains "$PARENT" 'accentColor: Config.networkDownload' 'download color is independently wired'
qsw_assert_count "$PARENT" 'Primitives.MorphGeometry {' 2 'upload/download rows each have MorphGeometry'
qsw_assert_count "$PARENT" 'NetworkStatRow {' 2 'two shared upload/download rows exist'
qsw_assert_contains "$PARENT" 'id: uploadRowMorph' 'upload row morph id'
qsw_assert_contains "$PARENT" 'id: downloadRowMorph' 'download row morph id'
qsw_assert_contains "$PARENT" 'progress: Config.networkShowUpload ? 1 : 0' 'upload row follows visibility setting'
qsw_assert_contains "$PARENT" 'progress: Config.networkShowDownload ? 1 : 0' 'download row follows visibility setting'
qsw_assert_contains "$PARENT" 'valueText: (root.monitor?.data?.net_stat?.speed_up ?? "0 B/s") + " / " + (root.monitor?.data?.net_stat?.up ?? "0 B")' 'upload speed/total payload'
qsw_assert_contains "$PARENT" 'valueText: (root.monitor?.data?.net_stat?.speed_down ?? "0 B/s") + " / " + (root.monitor?.data?.net_stat?.down ?? "0 B")' 'download speed/total payload'
qsw_assert_contains "$PARENT" 'readonly property real networkStatRowGap:' 'derived row spacing is exposed'
qsw_assert_contains "$PARENT" 'root.effectiveNetworkSpacing * root.firstRowGeometryHeight / root.firstRowTargetHeight' 'shared spacing adapts to morph geometry'
qsw_assert_contains "$PARENT" 'root.networkUploadRowHeight' 'upload row height is exposed'
qsw_assert_contains "$PARENT" 'root.networkDownloadRowHeight' 'download row height is exposed'
qsw_assert_contains "$PARENT" 'presentationMode: root.presentationMode' 'parent forwards presentation mode'
qsw_assert_contains "$PARENT" 'readonly property int effectiveNetworkSpacing:' 'effective spacing is calculated'
qsw_assert_contains "$PARENT" 'root.widePresentation ? 1.05 : 1' 'wide presentation spacing multiplier'
qsw_assert_not_contains "$PARENT" 'networkHorizontalPadding' 'obsolete shared horizontal padding is removed'

qsw_assert_contains "$ROW" 'Config.networkIconLeftPadding' 'row uses configurable icon left padding'
qsw_assert_contains "$ROW" 'Config.networkRightPadding' 'row uses configurable right padding'
qsw_assert_contains "$ROW" 'root.effectiveIconOffsetPadding * 2' 'icon offset contributes to vertical padding'
qsw_assert_contains "$ROW" 'Math.max(root.effectiveNetworkSpacing, Math.abs(root.iconOffsetY))' 'icon offset cannot clip row geometry'
qsw_assert_contains "$ROW" 'root.presentationMode === "compact"' 'compact row mode exists'
qsw_assert_contains "$ROW" 'root.presentationMode === "wide"' 'wide row mode exists'
qsw_assert_contains "$ROW" 'Config.networkValueFontSize' 'value font size is configurable'
qsw_assert_contains "$ROW" 'Config.networkFont' 'network font is configurable'
qsw_assert_contains "$ROW" 'Config.resolveFontFamily(Config.networkFont)' 'network font resolves through shared helper'
qsw_assert_not_contains "$ROW" 'Qt.application.font.family' 'row does not bypass configured font'
qsw_assert_contains "$ROW" 'horizontalAlignment: Text.AlignRight' 'value text stays right aligned'
qsw_assert_not_contains "$ROW" 'networkIconColumnWidth' 'obsolete fixed icon column is removed'

qsw_assert_delimiter_balance "$PARENT" 'NetworkStat QML delimiter balance'
qsw_assert_delimiter_balance "$ROW" 'NetworkStatRow QML delimiter balance'
if grep -Eq '^[[:space:]]*(Text|Row)[[:space:]]*\{' "$PARENT"; then
    echo 'NetworkStat duplicates row layout instead of using NetworkStatRow' >&2
    exit 1
fi
qsw_assert_count "$ROW" 'Text {' 5 'row keeps icon plus four presentation text nodes'
for item_id in compactSpeedText regularValueText wideSpeedText wideTotalText; do
    qsw_assert_contains "$ROW" "id: $item_id" "NetworkStatRow includes $item_id"
done
qsw_assert_contains "$ROW" 'height: Math.max(iconPixelSize, valuePixelSize) + root.effectiveIconOffsetPadding * 2' 'direction icon offset prevents glyph clipping'

echo 'Network stat row keeps derived icon column, shared spacing, and configurable value typography: OK'

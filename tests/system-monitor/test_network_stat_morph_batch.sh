#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
QML="$ROOT/components/NetworkStat.qml"
fail() { echo "Network stat MorphGeometry batch: FAIL: $*" >&2; exit 1; }

grep -Fq 'import "primitives" as Primitives' "$QML" || fail "shared primitive import missing"
for token in \
    'id: uploadRowMorph' \
    'id: downloadRowMorph' \
    'visible: Config.networkShowUpload || normalizedProgress > 0.001' \
    'visible: Config.networkShowDownload || normalizedProgress > 0.001' \
    'progress: Config.networkShowUpload ? 1 : 0' \
    'progress: Config.networkShowDownload ? 1 : 0' \
    'animationDuration: Config.animationDuration(180, "appearance")' \
    'readonly property real networkUploadRowHeight:' \
    'readonly property real networkDownloadRowHeight:' \
    'readonly property real networkStatRowGap:' \
    'y: Config.networkUploadFirst ? 0 : downloadRowMorph.geometryHeight + root.networkStatRowGap' \
    'y: Config.networkUploadFirst ? uploadRowMorph.geometryHeight + root.networkStatRowGap : 0' \
    'root.effectiveNetworkSpacing * root.firstRowGeometryHeight / root.firstRowTargetHeight' \
    'anchors.topMargin: root.effectiveTopPadding' \
    'anchors.bottomMargin: root.effectiveBottomPadding'; do
    grep -Fq "$token" "$QML" || fail "missing $token"
done


source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$QML" 'NetworkStat QML delimiter balance'
qsw_assert_count "$QML" 'Primitives.MorphGeometry {' 2 'upload and download have independent morphs'
qsw_assert_count "$QML" 'NetworkStatRow {' 2 'shared row component is reused twice'
qsw_assert_not_contains "$QML" $'visible: Config.networkShowUpload\n' 'upload row must not use instant visibility'
qsw_assert_not_contains "$QML" $'visible: Config.networkShowDownload\n' 'download row must not use instant visibility'
qsw_assert_before "$QML" 'id: uploadRowMorph' 'id: downloadRowMorph' 'morph declarations keep stable order'
qsw_assert_contains "$QML" 'y: Config.networkUploadFirst ? uploadRowMorph.geometryHeight + root.networkStatRowGap : 0' 'download row follows Upload in upload-first order'
qsw_assert_contains "$QML" 'y: Config.networkUploadFirst ? 0 : downloadRowMorph.geometryHeight + root.networkStatRowGap' 'upload row follows Download in download-first order'
qsw_assert_contains "$QML" 'root.networkUploadRowHeight' 'upload uses its own icon-aware target height'
qsw_assert_contains "$QML" 'root.networkDownloadRowHeight' 'download uses its own icon-aware target height'
qsw_assert_contains "$QML" 'height: Math.max(55, root.effectiveTopPadding' 'NetworkStat frame reserves offset space'
qsw_assert_contains "$ROOT/components/NetworkStatRow.qml" 'height: Math.max(iconPixelSize, valuePixelSize) + root.effectiveIconOffsetPadding * 2' 'row height reserves icon offset space'
qsw_assert_contains "$ROOT/CHECK.sh" 'run_test "$ROOT/tests/system-monitor/test_network_stat_morph_batch.sh"' 'network stat test is registered'
qsw_assert_delimiter_balance "$ROOT/components/NetworkStatRow.qml" 'NetworkStatRow QML delimiter balance'
printf 'Network stat MorphGeometry batch: OK\n'

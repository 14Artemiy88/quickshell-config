#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"

source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/notifications/Notifications.qml"
for needle in \
 'Math.ceil(contentBottomOffset + imageSpace + bottomSpace + progressSpace)' \
 $'const minimumCardHeight = hasLeadingVisual\n            ? root.notificationLeadingVisualSize + root.notificationCardPadding * 2\n            : (measuredSummaryHeight > 0 ? summaryTopOffset + measuredSummaryHeight + root.notificationCardPadding : appNameBottomOffset + root.notificationCardPadding)' \
 'return Math.max(minimumCardHeight, Math.ceil(contentBottomOffset + imageSpace + bottomSpace + progressSpace))' \
 'width: card.textColumnWidth' 'const bottomSpace = root.notificationCardPadding' \
 'return Math.max(leadingVisualMinimum, Math.round(52 * root.notificationUiScale), Math.ceil(summaryTopOffset + measuredSummaryHeight + summaryBottomSpace + progressSpace))'; do
 qsw_assert_contains "$source_file" "$needle" "$needle"
done
qsw_assert_not_contains "$source_file" 'Math.max(124, Math.ceil(contentBottomOffset + imageSpace + bottomSpace + progressSpace))' 'obsolete large minimum height'
echo 'notifications short-body compact height: OK'

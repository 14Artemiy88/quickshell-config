#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"
source "$ROOT/tests/lib/assertions.sh"
qsw_assert_contains "$FILE" 'function notificationImageLooksLikeLeadingIcon(width, height)' 'leading-icon classifier exists'
qsw_assert_section_contains "$FILE" 'function notificationImageLooksLikeLeadingIcon(width, height)' 'function notificationLocalImagePath' 'return smaller >= 24 && larger <= 256 && smaller / Math.max(1, larger) >= 0.85' 'production classifier retains exact size/aspect thresholds'
qsw_assert_contains "$FILE" 'notificationImageProbe.implicitWidth, notificationImageProbe.implicitHeight' 'classifier receives intrinsic dimensions'
qsw_assert_contains "$FILE" 'notificationImageProbe.status === Image.Ready' 'classifier waits for image decode'
qsw_assert_section_contains "$FILE" 'id: notificationImageProbe' 'property int progressValue' 'source: card.imageSource' 'probe uses the local preview source'
qsw_assert_contains "$FILE" '|| imageDataLooksLikeLeadingIcon' 'image-data shape contributes to leading icon classification'
qsw_assert_contains "$FILE" '&& !hasLeadingImage' 'separate image preview is suppressed for leading visuals'
qsw_assert_contains "$FILE" 'source: card.hasLeadingImage ? card.imageSource : card.appIconSource' 'leading image source takes precedence'

# Mirror the production classifier's integer-safe boundaries for the six fixed fixtures.
looks_like_leading_icon() {
    local width="$1" height="$2" larger smaller
    larger="$width"; (( height > larger )) && larger="$height"
    smaller="$width"; (( height < smaller )) && smaller="$height"
    (( smaller >= 24 && larger <= 256 && smaller * 100 >= larger * 85 ))
}
assert_case() {
    local width="$1" height="$2" expected="$3" label="$4" actual=0
    looks_like_leading_icon "$width" "$height" && actual=1 || actual=0
    [[ "$actual" -eq "$expected" ]] || {
        printf 'FAIL: %s expected %s, got %s\n' "$label" "$expected" "$actual" >&2
        return 1
    }
}
assert_case 48 48 1 'square 48px logo'
assert_case 128 120 1 'near-square avatar'
assert_case 160 90 0 'landscape attachment'
assert_case 512 512 0 'large square photo'
assert_case 16 16 0 'tiny decorative image'
assert_case 96 48 0 'wide logo'
echo 'notification image aspect/size classifier cases: 6/6 PASS'

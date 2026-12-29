#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# Popup creates a detached overlay surface, so a new declaration must receive
# an explicit geometry/typography scale review instead of inheriting only the
# transformed content-host scale.
mapfile -t popup_files < <(
    {
        find "$ROOT/components" -type f -name '*.qml' -print0
        printf '%s\0' "$ROOT/shell.qml"
    } | while IFS= read -r -d '' file; do
        if grep -Eq '(^|[^[:alnum:]_])Popup[[:space:]]*\{' "$file"; then
            printf '%s\n' "${file#"$ROOT"/}"
        fi
    done | LC_ALL=C sort
)
expected=(
    "components/Dashboard.qml"
    "components/settings/primitives/SettingsComboBox.qml"
    "components/settings/primitives/SettingsInfoPopup.qml"
    "components/settings/sections/SettingsTimerScheduleSection.qml"
)
if [[ "${popup_files[*]}" != "${expected[*]}" ]]; then
    printf 'Detached Popup inventory changed; review scale contract before updating this test.\n' >&2
    printf 'Expected:\n'; printf '  %s\n' "${expected[@]}"
    printf 'Found:\n'; printf '  %s\n' "${popup_files[@]}"
    exit 1
fi

DASHBOARD="$ROOT/components/Dashboard.qml"
COMBO="$ROOT/components/settings/primitives/SettingsComboBox.qml"
SCHEDULE="$ROOT/components/settings/sections/SettingsTimerScheduleSection.qml"
INFO_POPUP="$ROOT/components/settings/primitives/SettingsInfoPopup.qml"
WINDOW="$ROOT/components/WidgetWindow.qml"
BOTTOM_WIDGET="$ROOT/components/BottomWidget.qml"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
OSD="$ROOT/components/osd/SystemOsd.qml"
NOTIFICATIONS="$ROOT/components/notifications/Notifications.qml"

# Dashboard popup maps its anchor into Overlay coordinates and sizes its
# bounds/padding/controls using the drawer presentation scale.
grep -Fq 'anchorItem.mapToItem(overlayItem, anchorItem.width, 0)' "$DASHBOARD"
grep -Fq 'anchorItem.mapToItem(overlayItem, 0, anchorItem.height)' "$DASHBOARD"
grep -Fq 'width: Math.min(300 * root.drawerUiScale' "$DASHBOARD"
grep -Fq 'padding: Math.round(8 * root.drawerUiScale)' "$DASHBOARD"

# Settings ComboBox scales both row
# geometry and typography independently of the transformed Settings host.
grep -Fq 'readonly property real popupUiScale: Config.settingsUiScaleFactor()' "$COMBO"
grep -Fq 'height: Math.round(30 * root.popupUiScale)' "$COMBO"
grep -Fq 'Math.round(Config.settingsUiSize(11) * root.popupUiScale)' "$COMBO"

# Timer Schedule's Date Picker Popup is also parented to the owning Window overlay,
# so popup geometry and the calendar grid must scale independently as well.
grep -Fq 'readonly property real popupUiScale: Config.settingsUiScaleFactor()' "$SCHEDULE"
grep -Fq 'width: Math.round(284 * root.popupUiScale)' "$SCHEDULE"
grep -Fq 'height: Math.round(330 * root.popupUiScale)' "$SCHEDULE"
grep -Fq 'padding: Math.round(10 * root.popupUiScale)' "$SCHEDULE"
grep -Fq 'Math.round(32 * root.popupUiScale)' "$SCHEDULE"
grep -Fq 'Math.round(Config.settingsUiSize(10) * root.popupUiScale)' "$SCHEDULE"

# The shared pinned help popup is detached from the transformed Settings host.
# Its width, padding, typography and anchoring therefore scale explicitly.
grep -Fq 'Config.settingsUiSize(' "$INFO_POPUP"
grep -Fq 'anchorItem.mapToItem(hostItem, anchorItem.width / 2, 0)' "$INFO_POPUP"
grep -Fq 'textFormat: Text.PlainText' "$INFO_POPUP"

# Shared surfaces and windowed overlays follow their respective module scale.
grep -Fq 'scale: root.surfaceScale' "$WINDOW"
grep -Fq 'scale: root.surfaceScale' "$BOTTOM_WIDGET"
grep -Fq 'launcherEffectiveUiScale' "$LAUNCHER"
grep -Fq 'Config.moduleUiScale()' "$OSD"
grep -Fq 'notificationUiScale' "$NOTIFICATIONS"

printf 'Scaling overlay inventory: %s detached popups audited; shared surfaces and module overlays retain explicit scale contracts.\n' "${#popup_files[@]}"

#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SECTION="$ROOT/components/settings/sections/SettingsNetworkSection.qml"
WIDGET="$ROOT/components/NetworkStat.qml"
ROW="$ROOT/components/NetworkStatRow.qml"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
APPLY="$ROOT/js/settings/SettingsApplySystemVisual.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
for file in "$SECTION" "$WIDGET" "$ROW" "$CONFIG" "$DEFAULTS" "$APPLY" "$PERSIST" "$RESETS"; do test -f "$file"; done

# The controls are grouped by purpose; the font family uses the shared text-field primitive.
! grep -Fq 'import QtQuick.Dialogs' "$SECTION"
! grep -Fq 'FontDialog {' "$SECTION"
grep -Fq 'SettingsTextStyleEditor {' "$SECTION"
grep -Fq 'fontFamilyProperty: "networkUploadTextFont"' "$SECTION"
grep -Fq 'fontFamilyProperty: "networkDownloadTextFont"' "$SECTION"
grep -Fq 'heading: "Расположение"' "$SECTION"
grep -Fq 'heading: "Порядок строк"' "$SECTION"
grep -Fq 'heading: "Upload"' "$SECTION"
grep -Fq 'heading: "Download"' "$SECTION"
grep -Fq 'heading: "Компоновка иконок"' "$SECTION"
grep -Fq 'heading: "Текст"' "$SECTION"
grep -Fq 'targetProperty: "networkSpacing"' "$SECTION"
grep -Fq 'targetProperty: "networkTopPadding"' "$SECTION"
grep -Fq 'property int networkTopPadding: SettingsDefaults.value("networkTopPadding")' "$CONFIG"
grep -Fq 'networkTopPadding: 5' "$DEFAULTS"
! grep -Fq 'targetProperty: "networkIconSize"' "$SECTION"
grep -Fq 'targetProperty: "networkIconLeftPadding"' "$SECTION"
grep -Fq 'fontSizeProperty: "networkUploadTextFontSize"' "$SECTION"
grep -Fq 'fontSizeProperty: "networkDownloadTextFontSize"' "$SECTION"

# Removed duplicate/shared controls; the icon slot is now computed by the row.
for file in "$SECTION" "$WIDGET" "$ROW" "$CONFIG" "$DEFAULTS" "$APPLY" "$PERSIST" "$RESETS"; do
    if grep -Eq 'network(RowHeight|RowSpacing|HorizontalPadding|IconColumnWidth)' "$file"; then
        echo "Legacy network layout setting remains in $file" >&2
        exit 1
    fi
done

# New keys have full default, apply, snapshot, and profile-reset coverage.
for key in networkSpacing networkTopPadding networkIconLeftPadding networkUploadIcon networkUploadIconSize networkUploadIconColor networkUploadIconX networkUploadIconY networkUploadIconEnabled networkDownloadIcon networkDownloadIconSize networkDownloadIconColor networkDownloadIconX networkDownloadIconY networkDownloadIconEnabled networkUploadTextFont networkUploadTextFontSize networkUploadTextColor networkUploadTextX networkUploadTextY networkDownloadTextFont networkDownloadTextFontSize networkDownloadTextColor networkDownloadTextX networkDownloadTextY networkRightPadding networkUploadFirst; do
    grep -Fq "$key" "$CONFIG"
    grep -Fq "$key" "$DEFAULTS"
    grep -Fq "$key" "$PERSIST"
    grep -Fq "$key" "$RESETS"
done
grep -Fq 'networkTextRoles = ["networkUploadText", "networkDownloadText"]' "$APPLY"
for suffix in Font FontSize Color X Y; do grep -Fq 'networkRole + "'"$suffix"'"' "$APPLY"; done

# Whole-row style replaces the former split speed/total controls.
for old_key in networkSpeedFont networkTotalFont networkSpeedFontSize networkTotalFontSize; do
    ! grep -Fq "fontFamilyProperty: \"$old_key\"" "$SECTION"
    ! grep -Fq "$old_key: config.$old_key" "$ROOT/js/settings/SettingsPersistence.js"
done

# Direction-specific controls and icon offsets are independently persisted and reset.
for token in 'networkUploadIcon' 'networkDownloadIcon' 'networkUploadIconSize' 'networkDownloadIconSize' 'networkUploadIconX' 'networkDownloadIconX' 'networkUploadIconY' 'networkDownloadIconY' 'networkUploadIconEnabled' 'networkDownloadIconEnabled' 'networkUploadFirst' 'network-upload-color' 'network-download-color'; do
    grep -Fq "$token" "$SECTION"
done
grep -Fq 'nested: { colors: ["networkUpload"] }' "$SECTION"
grep -Fq 'nested: { colors: ["networkDownload"] }' "$SECTION"
! grep -Fq 'networkIconSize' "$CONFIG"
! grep -Fq 'networkIconSize: config.networkIconSize' "$PERSIST"
grep -Fq 'networkUploadIconSize: config.networkUploadIconSize' "$PERSIST"
grep -Fq 'networkDownloadIconSize: config.networkDownloadIconSize' "$PERSIST"
# Icon Y overlays are independent from row geometry and each other.
grep -Fq 'anchors.topMargin: root.effectiveTopPadding' "$WIDGET"
grep -Fq 'readonly property real networkStatRowGap:' "$WIDGET"
grep -Fq 'root.effectiveNetworkSpacing * root.firstRowGeometryHeight / root.firstRowTargetHeight' "$WIDGET"
grep -Fq 'Config.networkUploadTextY * root.presentationSizeFactor' "$WIDGET"
grep -Fq 'Config.networkDownloadTextY * root.presentationSizeFactor' "$WIDGET"
grep -Fq 'NetworkStatIconLayout.rowHeight(' "$ROW"
! grep -Fq 'iconOffsetY' "$ROW"
grep -Fq 'NetworkStatIconLayout.rowHeight(' "$WIDGET"
grep -Fq 'NetworkStatIconLayout.iconY(' "$WIDGET"
grep -Fq 'id: uploadIconText' "$WIDGET"
grep -Fq 'id: downloadIconText' "$WIDGET"
! grep -Fq 'anchors.leftMargin: Config.networkHorizontalPadding' "$WIDGET"
! grep -Fq 'anchors.rightMargin: Config.networkHorizontalPadding' "$WIDGET"

echo 'Network settings layout refactor: OK'

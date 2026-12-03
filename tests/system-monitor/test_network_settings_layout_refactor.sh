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
grep -Fq 'SettingsFontField {' "$SECTION"
grep -Fq 'targetProperty: "networkFont"' "$SECTION"
grep -Fq 'heading: "Расположение"' "$SECTION"
grep -Fq 'heading: "Порядок строк"' "$SECTION"
grep -Fq 'heading: "Upload"' "$SECTION"
grep -Fq 'heading: "Download"' "$SECTION"
grep -Fq 'heading: "Общие иконки"' "$SECTION"
grep -Fq 'heading: "Текст"' "$SECTION"
grep -Fq 'targetProperty: "networkSpacing"' "$SECTION"
grep -Fq 'targetProperty: "networkTopPadding"' "$SECTION"
grep -Fq 'property int networkTopPadding: 5' "$CONFIG"
grep -Fq 'networkTopPadding: 5' "$DEFAULTS"
grep -Fq 'targetProperty: "networkIconSize"' "$SECTION"
grep -Fq 'targetProperty: "networkIconLeftPadding"' "$SECTION"
grep -Fq 'targetProperty: "networkValueFontSize"' "$SECTION"

# Removed duplicate/shared controls; the icon slot is now computed by the row.
for file in "$SECTION" "$WIDGET" "$ROW" "$CONFIG" "$DEFAULTS" "$APPLY" "$PERSIST" "$RESETS"; do
    if grep -Eq 'network(RowHeight|RowSpacing|HorizontalPadding|IconColumnWidth)' "$file"; then
        echo "Legacy network layout setting remains in $file" >&2
        exit 1
    fi
done

# New keys have full default, apply, snapshot, and profile-reset coverage.
for key in networkSpacing networkTopPadding networkFont networkIconSize networkIconLeftPadding networkValueFontSize networkRightPadding networkUploadFirst networkUploadIcon networkDownloadIcon networkUploadIconOffsetY networkDownloadIconOffsetY; do
    grep -Fq "$key" "$CONFIG"
    grep -Fq "$key" "$DEFAULTS"
    grep -Fq "$key" "$APPLY"
    grep -Fq "$key" "$PERSIST"
    grep -Fq "$key" "$RESETS"
done

# Direction-specific controls and icon offsets are independently persisted and reset.
for token in 'networkUploadIcon' 'networkDownloadIcon' 'networkUploadIconOffsetY' 'networkDownloadIconOffsetY' 'networkUploadFirst' 'network-upload-color' 'network-download-color'; do
    grep -Fq "$token" "$SECTION"
done
grep -Fq 'nested: { colors: ["networkUpload"] }' "$SECTION"
grep -Fq 'nested: { colors: ["networkDownload"] }' "$SECTION"
# Row geometry reserves enough space for the maximum configured icon offset.
grep -Fq 'anchors.topMargin: root.effectiveTopPadding' "$WIDGET"
grep -Fq 'readonly property real networkStatRowGap:' "$WIDGET"
grep -Fq 'root.effectiveNetworkSpacing * root.firstRowGeometryHeight / root.firstRowTargetHeight' "$WIDGET"
grep -Fq 'Math.max(root.effectiveNetworkSpacing, Math.abs(root.iconOffsetY))' "$ROW"
grep -Fq 'root.effectiveIconOffsetPadding * 2' "$ROW"
! grep -Fq 'anchors.leftMargin: Config.networkHorizontalPadding' "$WIDGET"
! grep -Fq 'anchors.rightMargin: Config.networkHorizontalPadding' "$WIDGET"

echo 'Network settings layout refactor: OK'

#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PLAYER="$ROOT/components/Player.qml"
NETWORK="$ROOT/components/NetworkStat.qml"
CLOCK="$ROOT/components/TimeWidget.qml"
NETWORK_SETTINGS="$ROOT/components/settings/sections/SettingsNetworkSection.qml"
CLOCK_SETTINGS="$ROOT/components/settings/sections/SettingsTimeSection.qml"
for file in "$PLAYER" "$NETWORK" "$CLOCK" "$NETWORK_SETTINGS" "$CLOCK_SETTINGS"; do test -f "$file"; done

grep -Fq 'readonly property bool dashboardMediaActive:' "$PLAYER"
grep -Fq 'running: Settings.loaded && Settings.player && root.dashboardMediaActive' "$PLAYER"
grep -Fq 'root.dashboardMediaActive && Settings.player' "$PLAYER"
grep -Fq 'Config.networkUploadIconOffsetY' "$NETWORK"
grep -Fq 'Config.networkDownloadIconOffsetY' "$NETWORK"
grep -Fq 'Config.clockTimeOffsetY' "$CLOCK"
grep -Fq 'networkUploadIconOffsetY' "$NETWORK_SETTINGS"
grep -Fq 'networkDownloadIconOffsetY' "$NETWORK_SETTINGS"
grep -Fq 'clockTimeOffsetY' "$CLOCK_SETTINGS"

printf 'Player polling gate, independent Network directions and Clock Y offset: OK\n'

#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

files=(
  components/NetworkStat.qml
  components/NetworkStatRow.qml
  components/TimeWidget.qml
  components/Player.qml
  components/settings/sections/SettingsNetworkSection.qml
  components/settings/sections/SettingsTimeSection.qml
)
for relative in "${files[@]}"; do
  qsw_assert_delimiter_balance "$ROOT/$relative" "QML delimiter balance: $relative"
done
printf 'QML delimiter balance for all six changed components: OK\n'

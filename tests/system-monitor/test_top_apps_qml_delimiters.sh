#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

files=(
  components/TopApps.qml
  components/Volumes.qml
  components/settings/sections/SettingsCpuRamSection.qml
  components/TimeWidget.qml
  components/CpuWidget.qml
  components/CpuGraph.qml
  components/WeatherForecastItem.qml
  shell.qml
)
for relative in "${files[@]}"; do
  qsw_assert_delimiter_balance "$ROOT/$relative" "$relative delimiter balance"
done
printf 'Top Apps / CPU-RAM / Weather QML delimiter balance: OK (%s files)\n' "${#files[@]}"

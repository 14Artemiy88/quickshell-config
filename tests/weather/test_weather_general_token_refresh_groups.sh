#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
qsw_assert_ancestor_object_contains "$source_file" 'SettingsGroup {' 'heading: "Токен Gismeteo"' 'id: token' 'Gismeteo token remains in its own framed group'
qsw_assert_ancestor_object_contains "$source_file" 'SettingsGroup {' 'heading: "Токен Gismeteo"' 'Введите токен Gismeteo'
for field in weatherNowIntervalField weatherHourlyIntervalField weatherDailyIntervalField weatherRetryDelayField weatherManualCooldownField; do
    qsw_assert_ancestor_object_contains "$source_file" 'SettingsGroup {' 'heading: "Время обновлений"' "$field" 'weather refresh controls stay in the refresh frame'
    qsw_assert_ancestor_object_not_contains "$source_file" 'SettingsGroup {' 'heading: "Токен Gismeteo"' "$field" 'refresh control must not leak into token frame'
done
qsw_assert_ancestor_object_not_contains "$source_file" 'SettingsGroup {' 'heading: "Время обновлений"' 'id: token' 'token field must not leak into refresh frame'
qsw_assert_count "$source_file" 'heading: "Время обновлений"' 1 'single update-interval frame exists'
printf 'Weather General token/update interval frame split: OK\n'

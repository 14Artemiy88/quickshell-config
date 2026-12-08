#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
FILE="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
headings=(
  'Токен Gismeteo' 'Иконка текущей погоды' 'Ширина блоков' 'Выравнивание блоков'
  'Шрифт по умолчанию' 'Текст текущей погоды' 'Ширина описания' 'Стрелка ветра' 'Базовая геометрия блоков'
  'Время обновлений' 'Температура комфорта' 'Почасовой блок' 'Дневной прогноз'
)
for heading in "${headings[@]}"; do
  qsw_assert_count "$FILE" "heading: \"$heading\"" 1 "one explicit frame heading: $heading"
  qsw_assert_not_contains "$FILE" "text: \"$heading\"" "legacy title removed: $heading"
done
printf 'Weather explicit frame headings: OK (%s headings)\n' "${#headings[@]}"

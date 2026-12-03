#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsCalendarSection.qml"
for pair in \
  'Стрелки навигации|host.currentPageSubTabIndex === 0' \
  'Выходные и отмеченные дни|host.currentPageSubTabIndex === 1' \
  'Прошедшие дни|host.currentPageSubTabIndex === 1' \
  'Появление модуля|host.currentPageSubTabIndex === 3'; do
    heading=${pair%%|*}; guard=${pair#*|}; marker="heading: \"$heading\""
    qsw_assert_count "$SECTION" "$marker" 1 "one Calendar frame heading: $heading"
    qsw_assert_ancestor_object_contains "$SECTION" 'SettingsGroup {' "$marker" 'showFrame: true' "framed Calendar group: $heading"
    qsw_assert_ancestor_object_contains "$SECTION" 'SettingsGroup {' "$marker" 'visible:' "Calendar visibility binding: $heading"
    qsw_assert_ancestor_object_contains "$SECTION" 'SettingsGroup {' "$marker" "$guard" "Calendar tab guard: $heading"
    qsw_assert_ancestor_object_not_contains "$SECTION" 'SettingsGroup {' "$marker" "text: \"$heading\"" "no duplicate Calendar title: $heading"
done
qsw_assert_delimiter_balance "$SECTION" 'Calendar settings QML delimiter balance'
printf 'Calendar explicit frame headings: OK (4 headings)\n'

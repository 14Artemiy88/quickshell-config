#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
RU="$ROOT/README.md"
EN="$ROOT/README.en.md"
fail() { printf 'README product-only contract: %s\n' "$1" >&2; exit 1; }

[[ -f "$RU" && -f "$EN" ]] || fail "both language READMEs must exist"
[[ ! -e "$ROOT/docs" ]] || fail "development-only docs directory must not be shipped"
for readme in "$RU" "$EN"; do
  ! grep -Fq 'docs/' "$readme" || fail "README must not link the removed docs directory: ${readme##*/}"
  if grep -Eiq '(^|[^[:alnum:]])v[0-9]{3,}([^[:alnum:]]|$)|(^|[^[:alnum:]])[0-9]+\.[0-9]+(\.[0-9]+)?([^[:alnum:]]|$)|version[[:space:]_-]*history|release[[:space:]_-]*history|история[[:space:]]+версий|история[[:space:]]+изменений' "$readme"; then
    fail "README contains version history or a version number: ${readme##*/}"
  fi
done

for section in 'Возможности' 'Требования' 'Установка и запуск' 'Проверки для разработчиков' 'Лицензия'; do
  grep -Eq "^##{1,2} ${section}$" "$RU" || fail "Russian README missing product section: $section"
done
for section in 'Features' 'Requirements' 'Install and launch' 'Developer checks' 'License'; do
  grep -Eq "^##{1,2} ${section}$" "$EN" || fail "English README missing product section: $section"
done
grep -Fq '[English](README.en.md)' "$RU" || fail "Russian README must link to English"
grep -Fq '[Русский](README.md)' "$EN" || fail "English README must link to Russian"
! grep -Fq '## English' "$RU" || fail "English content must stay in README.en.md"
! grep -Fq '## Русский' "$EN" || fail "Russian content must stay in README.md"

check_features_table() {
  local file="$1" heading="$2" expected_rows="$3"
  awk -v heading="$heading" -v expected="$expected_rows" '
    $0 == heading { in_section = 1; next }
    in_section && /^##[[:space:]]/ { in_section = 0 }
    in_section {
      if ($0 ~ /^\|/) {
        if (table_ended) {
          printf "Markdown table row appears after prose in %s:%d\n", FILENAME, FNR > "/dev/stderr"
          exit 1
        }
        rows++
        next
      }
      if (rows > 0 && $0 ~ /[^[:space:]]/) table_ended = 1
    }
    END {
      if (rows != expected) {
        printf "Expected %d contiguous feature rows in %s, found %d\n", expected, FILENAME, rows > "/dev/stderr"
        exit 1
      }
    }
  ' "$file" || fail "Features table must be contiguous in ${file##*/}"
}
check_features_table "$RU" '## Возможности' 8
check_features_table "$EN" '## Features' 8

printf 'Bilingual product READMEs contain contiguous feature tables, no version history or development-doc links: OK\n'

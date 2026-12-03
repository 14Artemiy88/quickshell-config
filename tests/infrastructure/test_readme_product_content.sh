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

for section in '### Возможности' '### Требования' '### Установка и запуск' '### Разработка и тесты' '### Лицензия'; do
  grep -Fq "$section" "$RU" || fail "Russian README missing product section: $section"
done
for section in '### Features' '### Requirements' '### Install and update' '### Development and tests' '### License'; do
  grep -Fq "$section" "$EN" || fail "English README missing product section: $section"
done
grep -Fq '[English](README.en.md)' "$RU" || fail "Russian README must link to English"
grep -Fq '[Русский](README.md)' "$EN" || fail "English README must link to Russian"
! grep -Fq '## English' "$RU" || fail "English content must stay in README.en.md"
! grep -Fq '## Русский' "$EN" || fail "Russian content must stay in README.md"

printf 'Bilingual product READMEs contain no version history or development-doc links: OK\n'

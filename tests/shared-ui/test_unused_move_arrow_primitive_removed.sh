#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RETIRED="$ROOT/components/primitives/MoveArrowButton.qml"
[[ ! -e "$RETIRED" ]] || { echo 'unused MoveArrowButton.qml must be removed' >&2; exit 1; }
qsw_assert_not_contains "$ROOT/qmldir" 'MoveArrowButton' 'retired primitive qmldir registration'
while IFS= read -r -d '' file; do
  qsw_assert_not_contains "$file" 'MoveArrowButton' "runtime QML reference in ${file#"$ROOT/"}"
done < <(find "$ROOT/components" -type f -name '*.qml' -print0)
printf 'Unused MoveArrowButton primitive removed from source, manifest and runtime QML: OK\n'

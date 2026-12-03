#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
CHECK="$ROOT/CHECK.sh"
mapfile -t test_files < <(find "$ROOT/tests" -type f -name 'test_*.sh' -printf '%P\n' | sort)
mapfile -t registered < <(grep -oE 'tests/[A-Za-z0-9_./-]+\.sh' "$CHECK" | sed 's#^tests/##' | sort)
[[ "${#test_files[@]}" -eq "${#registered[@]}" ]] || {
  printf 'Test inventory mismatch: files=%s registrations=%s\n' "${#test_files[@]}" "${#registered[@]}" >&2
  exit 1
}
for relative_path in "${test_files[@]}"; do
  [[ "$(printf '%s\n' "${registered[@]}" | grep -Fxc "$relative_path")" -eq 1 ]] || {
    printf 'Test is not registered exactly once: %s\n' "$relative_path" >&2
    exit 1
  }
done
[[ -z "$(printf '%s\n' "${registered[@]}" | uniq -d)" ]]
last_run="$(grep -nE '^[[:space:]]*run_test[[:space:]]+' "$CHECK" | tail -n 1 | cut -d: -f1)"
count_check="$(grep -nF 'if ((CHECK_CURRENT != CHECK_TOTAL)); then' "$CHECK" | cut -d: -f1)"
[[ -n "$last_run" && -n "$count_check" && "$last_run" -lt "$count_check" ]]
[[ ! -e "$ROOT/docs" ]]
printf 'Test inventory and runner finalization: %s/%s categorized tests registered exactly once: OK\n' "${#test_files[@]}" "${#registered[@]}"

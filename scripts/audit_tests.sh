#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK="$ROOT/CHECK.sh"
TEST_DIR="$ROOT/tests"
[[ -f "$CHECK" && -d "$TEST_DIR" ]] || {
  printf 'test audit: CHECK.sh or tests directory is missing\n' >&2
  exit 2
}

# Use paths relative to tests/ so categorized test directories remain first-class.
mapfile -t registered < <(
  grep -E '^[[:space:]]*(run_test|run_step)[[:space:]]+' "$CHECK" |
    grep -oE 'tests/[^" ]+\.sh' |
    sed -E 's#^tests/##'
)
mapfile -t test_files < <(find "$TEST_DIR" -type f -name 'test_*.sh' -printf '%P\n' | sort)

declare -A registration_counts=()
for relative_path in "${registered[@]}"; do
  registration_counts["$relative_path"]=$(( ${registration_counts["$relative_path"]:-0} + 1 ))
done

missing=0
unregistered=0
repeated=0
for relative_path in "${!registration_counts[@]}"; do
  [[ -f "$TEST_DIR/$relative_path" ]] || {
    printf '  Missing file: %s\n' "$relative_path"
    ((missing+=1))
  }
  if (( registration_counts[$relative_path] > 1 )); then
    printf '  Repeated registration: %s (%d)\n' "$relative_path" "${registration_counts[$relative_path]}"
    ((repeated+=1))
  fi
done
for relative_path in "${test_files[@]}"; do
  [[ -n "${registration_counts[$relative_path]:-}" ]] || {
    printf '  Unregistered file: %s\n' "$relative_path"
    ((unregistered+=1))
  }
done

printf 'Test inventory: %d CHECK registrations, %d categorized test files\n' "${#registered[@]}" "${#test_files[@]}"
printf 'Registration mismatches: missing=%d, unregistered=%d, registered-more-than-once=%d\n' "$missing" "$unregistered" "$repeated"

# Compare normalized source payloads while preserving category paths in the report.
declare -A digest_groups=()
for relative_path in "${test_files[@]}"; do
  digest="$(sed -E '/^[[:space:]]*#/d; /^[[:space:]]*$/d; s/[[:space:]]+/ /g; s/^ //; s/ $//' "$TEST_DIR/$relative_path" | sha256sum | awk '{print $1}')"
  digest_groups["$digest"]+=" $relative_path"
done
exact_groups=0
for digest in "${!digest_groups[@]}"; do
  read -r -a names <<<"${digest_groups[$digest]}"
  if ((${#names[@]} > 1)); then
    ((exact_groups+=1))
    printf '  Exact source duplicate: %s\n' "${names[*]}"
  fi
done
printf 'Exact source duplicate groups: %d\n' "$exact_groups"
printf 'Semantic overlap candidates: not computed by the shell inventory; review focused test contracts manually.\n'

if (( missing || unregistered || repeated || exact_groups )); then
  exit 1
fi

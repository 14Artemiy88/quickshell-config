#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK="$ROOT/CHECK.sh"
TEST_DIR="$ROOT/tests"
[[ -f "$CHECK" && -d "$TEST_DIR" ]] || {
  printf 'test audit: CHECK.sh or tests directory is missing\n' >&2
  exit 2
}

mapfile -t registered < <(grep -oE 'run_test "\$ROOT/tests/[^" ]+"' "$CHECK" | sed -E 's#.*tests/([^" ]+)"#\1#')
declare -A registration_counts=()
for name in "${registered[@]}"; do
  registration_counts["$name"]=$(( ${registration_counts["$name"]:-0} + 1 ))
done

mapfile -t test_files < <(find "$TEST_DIR" -maxdepth 1 -type f -name 'test_*.sh' -printf '%f\n' | sort)
missing=0
unregistered=0
repeated=0
for name in "${!registration_counts[@]}"; do
  [[ -f "$TEST_DIR/$name" ]] || { printf '  Missing file: %s\n' "$name"; ((missing+=1)); }
  if (( registration_counts[$name] > 1 )); then
    printf '  Repeated registration: %s (%d)\n' "$name" "${registration_counts[$name]}"
    ((repeated+=1))
  fi
done
for name in "${test_files[@]}"; do
  [[ -n "${registration_counts[$name]:-}" ]] || { printf '  Unregistered file: %s\n' "$name"; ((unregistered+=1)); }
done

printf 'Test inventory: %d CHECK registrations, %d test files\n' "${#registered[@]}" "${#test_files[@]}"
printf 'Registration mismatches: missing=%d, unregistered=%d, registered-more-than-once=%d\n' "$missing" "$unregistered" "$repeated"

# Compare the same normalized source payload used by the old audit. This is a
# review aid only; exact/near-duplicate candidates must still be inspected.
declare -A digest_groups=()
for name in "${test_files[@]}"; do
  digest="$(sed -E '/^[[:space:]]*#/d; /^[[:space:]]*$/d; s/[[:space:]]+/ /g; s/^ //; s/ $//' "$TEST_DIR/$name" | sha256sum | awk '{print $1}')"
  digest_groups["$digest"]+=" $name"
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

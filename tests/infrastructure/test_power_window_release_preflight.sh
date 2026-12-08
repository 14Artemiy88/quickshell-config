#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
CHECK="$ROOT/CHECK.sh"
fail() { printf 'Power Window release preflight: %s\n' "$1" >&2; exit 1; }

# Before the version-1900 full CHECK, keep the complete Power Window contract
# represented by individually registered tests in the normal CHECK runner.
required_tests=(
    hotkeys/test_power_window_surface.sh
    hotkeys/test_power_window_surface_transition_matrix.sh
    hotkeys/test_power_window_action_preferences.sh
    hotkeys/test_power_window_layout_animation.sh
    hotkeys/test_power_window_live_profile_updates.sh
    hotkeys/test_power_window_profile_compatibility.sh
    settings/test_settings_power_window_page.sh
    settings/test_settings_hotkeys_profile_integration.sh
)

for relative_path in "${required_tests[@]}"; do
    test_path="$ROOT/tests/$relative_path"
    [[ -f "$test_path" ]] || fail "required test is missing: $relative_path"
    registration_count="$(grep -Fxc "run_test \"\$ROOT/tests/$relative_path\"" "$CHECK" || true)"
    [[ "$registration_count" -eq 1 ]] || fail "expected exactly one CHECK registration for $relative_path; found $registration_count"
done

# The QML runtime suite must remain explicit about an unavailable runtime:
# ordinary CHECK may skip it, while Plasma validation can require it to fail closed.
QML_RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
[[ -x "$QML_RUNNER" ]] || fail 'shared QML runner is missing or not executable'
grep -Fq 'QSW_REQUIRE_QUICKSHELL' "$QML_RUNNER" || fail 'required-runtime gate is missing from the QML runner'

# Preserve archive hygiene and the established CHECK inventory finalization.
[[ ! -e "$ROOT/docs" ]] || fail 'docs directory must remain excluded from release sources'
grep -Fq 'if ((CHECK_CURRENT != CHECK_TOTAL)); then' "$CHECK" || fail 'CHECK finalization guard is missing'

printf 'Power Window release preflight: %d required tests registered once; QML runtime gate and release hygiene: OK\n' "${#required_tests[@]}"

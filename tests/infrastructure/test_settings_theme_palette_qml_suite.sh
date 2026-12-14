#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/appearance/theme_profile_colors.qml"
THEMES="$ROOT/js/settings/SettingsThemes.js"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$THEMES" ]] || {
    echo 'Theme palette QML suite, runner, or palette source is missing' >&2
    exit 1
}
[[ "$(grep -Fc 'Test.runCase(' "$SUITE" || true)" -eq 7 ]] || {
    echo 'Theme palette QML suite must contain exactly seven cases' >&2
    exit 1
}
grep -Fq 'Test.finish("appearance-theme-profile-colors", 7)' "$SUITE" || {
    echo 'Theme palette QML suite result marker is incorrect' >&2
    exit 1
}
grep -Fq '"Breeze": {' "$THEMES" || {
    echo 'Built-in Breeze palette is missing' >&2
    exit 1
}
grep -Fq 'Breeze: "Светлая палитра KDE Plasma Breeze"' "$THEMES" || {
    echo 'Built-in Breeze description is missing' >&2
    exit 1
}
grep -Fq '"Breeze Dark": {' "$THEMES" || {
    echo 'Built-in Breeze Dark palette is missing' >&2
    exit 1
}
grep -Fq '"Breeze Dark": "Тёмная палитра KDE Plasma Breeze"' "$THEMES" || {
    echo 'Built-in Breeze Dark description is missing' >&2
    exit 1
}
# Keep core Breeze Dark RGB roles aligned with KDE's upstream BreezeDark.colors
# and the QPalette derived from that scheme.
for expected in \
    'baseColor: "#393e43"' \
    'accent: "#3daee9"' \
    'background: "#e6202326"' \
    'text: "#fcfcfc"' \
    'textMuted: "#a1a9b1"' \
    'textDim: "#a1a9b1"' \
    'textDisabled: "#606263"' \
    'black: "#141618"' \
    'calendarBackground: "#f2141618"' \
    'settingsBackground: "#f2202326"' \
    'settingsBorder: "#2e3337"' \
    'playerProgressTrack: "#661d1f22"' \
    'volumeTrack: "#991d1f22"' \
    'networkUpload: "#27ae60"' \
    'networkDownload: "#1d99f3"'; do
    grep -Fq "$expected" "$THEMES" || {
        printf 'Breeze Dark palette is missing KDE role value: %s\n' "$expected" >&2
        exit 1
    }
done
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_settings_theme_palette_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Theme palette QML suite must be registered exactly once' >&2
    exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'Theme palette QML suite delimiters'
qsw_assert_delimiter_balance "$THEMES" 'Built-in theme palette delimiters'

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || {
        printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2
        exit 1
    }
    printf 'SKIP: Theme palette QML suite not executed: %s\n' "$binary"
fi
printf 'Theme palette QML suite: seven color/persistence cases registered and guarded: OK\n'

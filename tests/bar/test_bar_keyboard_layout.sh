#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf -- "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/bin"

cat > "$TMP_DIR/bin/qdbus6" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
[[ "${1:-}" == "--literal" && "${2:-}" == "org.kde.keyboard" && "${3:-}" == "/Layouts" ]] || exit 90
case "${4:-}" in
    org.kde.KeyboardLayouts.getLayout) printf '1\n' ;;
    org.kde.KeyboardLayouts.getLayoutsList)
        printf '[Argument: a(sss) {[Argument: (sss) "us", "", "English (US)"], [Argument: (sss) "ru", "phonetic", "Русская, фонетическая"]}]\n'
        ;;
    *) exit 91 ;;
esac
MOCK
chmod +x "$TMP_DIR/bin/qdbus6"
output="$(PATH="$TMP_DIR/bin:/usr/bin:/bin" "$ROOT/scripts/bar_keyboard_layout")"
[[ "$(jq -r '.state' <<< "$output")" == available ]] || { echo 'KDE keyboard layout was not detected' >&2; exit 1; }
[[ "$(jq -r '.code' <<< "$output")" == ru ]] || { echo 'Current keyboard layout code was not read' >&2; exit 1; }
[[ "$(jq -r '.layout' <<< "$output")" == RU ]] || { echo 'Russian layout indicator label is incorrect' >&2; exit 1; }
[[ "$(jq -r '.name' <<< "$output")" == 'Русская, фонетическая' ]] || { echo 'Layout display name was not parsed with embedded punctuation' >&2; exit 1; }
[[ "$(jq -r '.variant' <<< "$output")" == phonetic ]] || { echo 'Active XKB variant was not returned' >&2; exit 1; }
[[ "$(jq -r '.key' <<< "$output")" == ru:phonetic ]] || { echo 'Stable active layout key was not returned' >&2; exit 1; }
[[ "$(jq '.layouts | length' <<< "$output")" -eq 2 ]] || { echo 'The configured keyboard layout catalog was not returned' >&2; exit 1; }
[[ "$(jq -r '.layouts[0].key' <<< "$output")" == us ]] || { echo 'The English layout entry is missing from the catalog' >&2; exit 1; }
[[ "$(jq -r '.layouts[1].name' <<< "$output")" == 'Русская, фонетическая' ]] || { echo 'The Russian variant label was not preserved in the catalog' >&2; exit 1; }

cat > "$TMP_DIR/bin/qdbus6" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
case "${4:-}" in
    org.kde.KeyboardLayouts.getLayout) printf '[Argument: u 0]\n' ;;
    org.kde.KeyboardLayouts.getLayoutsList)
        printf '[Argument: a(sss) {[Argument: (sss) "us", "", "English (US)"], [Argument: (sss) "ru", "phonetic", "Русская"]}]\n'
        ;;
    *) exit 91 ;;
esac
MOCK
chmod +x "$TMP_DIR/bin/qdbus6"
output="$(PATH="$TMP_DIR/bin:/usr/bin:/bin" "$ROOT/scripts/bar_keyboard_layout")"
[[ "$(jq -r '.layout' <<< "$output")" == EN ]] || { echo 'Wrapped qdbus uint layout index was not parsed' >&2; exit 1; }
[[ "$(jq -r '.key' <<< "$output")" == us ]] || { echo 'The active unvarianted layout key is incorrect' >&2; exit 1; }

cat > "$TMP_DIR/bin/qdbus6" <<'MOCK'
#!/usr/bin/env bash
exit 1
MOCK
chmod +x "$TMP_DIR/bin/qdbus6"
output="$(PATH="$TMP_DIR/bin:/usr/bin:/bin" "$ROOT/scripts/bar_keyboard_layout")"
[[ "$(jq -r '.state' <<< "$output")" == unavailable ]] || { echo 'Unavailable KDE keyboard D-Bus service was not hidden' >&2; exit 1; }

printf 'Bar keyboard layout: KDE DBus tuple parsing, active layout identity, full configured layout catalog, labels, and unavailable fallback: OK\n'

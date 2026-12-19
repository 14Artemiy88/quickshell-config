#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
LIST="$ROOT/scripts/launcher_wallpapers"
SET="$ROOT/scripts/set_wallpaper"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

wallpaper_dir="$TMP/Pictures/Wallpapers"
mkdir -p "$wallpaper_dir/nested" "$wallpaper_dir/folder-that-looks-like-an-image.jpg"
touch "$wallpaper_dir/A sunrise.jpg" "$wallpaper_dir/βета \"wide\".png" "$wallpaper_dir/not-an-image.txt" "$wallpaper_dir/nested/Deep blue.WEBP"

"$LIST" "$wallpaper_dir" 42 > "$TMP/catalog.json"
jq -e --arg unicode_name 'βета "wide".png' '
  .generation == 42 and .error == "" and (.items | length) == 3 and
  any(.items[]; .name == "A sunrise.jpg") and
  any(.items[]; .name == $unicode_name) and
  any(.items[]; .name == "Deep blue.WEBP") and
  all(.items[]; (.path | startswith("/")))
' "$TMP/catalog.json" >/dev/null

echo 'Wallpaper catalog script: extension filtering, JSON escaping, nested files and generation: OK'

HOME="$TMP" TEST_HOME="$TMP" "$LIST" "~/Pictures/Wallpapers" 44 > "$TMP/tilde.json"
jq -e --arg expected "$TMP/Pictures/Wallpapers" '.error == "" and .directory == $expected' "$TMP/tilde.json" >/dev/null
echo 'Wallpaper catalogue tilde path expansion: OK'

HOME="$TMP" TEST_HOME="$TMP" "$LIST" '$HOME/Pictures/Wallpapers' 45 > "$TMP/home-variable.json"
jq -e --arg expected "$TMP/Pictures/Wallpapers" '.error == "" and .directory == $expected' "$TMP/home-variable.json" >/dev/null
echo 'Wallpaper catalogue $HOME path expansion: OK'

"$LIST" "$TMP/missing" 43 > "$TMP/missing.json"
jq -e '.generation == 43 and .error == "directory-not-found" and .items == []' "$TMP/missing.json" >/dev/null
echo 'Wallpaper missing-directory response: OK'

# Two monitor overrides must produce independent catalogues. Repeated basenames
# are expected to remain distinct because favorites and usage are keyed by the
# full image path, not by the directory-local filename.
monitor_root="$TMP/monitor-wallpapers"
dp_dir="$monitor_root/DP-2"
hdmi_dir="$monitor_root/HDMI-A-1"
global_dir="$monitor_root/global-fallback"
mkdir -p "$dp_dir" "$hdmi_dir" "$global_dir"
touch \
    "$dp_dir/shared-name.jpg" "$dp_dir/dp-only.png" \
    "$hdmi_dir/shared-name.jpg" "$hdmi_dir/hdmi-only.webp" \
    "$global_dir/should-not-leak.jpg"

"$LIST" "$dp_dir" 101 > "$TMP/dp-catalog.json"
jq -e --arg dir "$dp_dir" --arg shared "$dp_dir/shared-name.jpg" --arg only "$dp_dir/dp-only.png" '
  .generation == 101 and .directory == $dir and .error == "" and
  (.items | length) == 2 and
  ([.items[].path] | sort) == ([$shared, $only] | sort) and
  all(.items[]; (.path | startswith($dir + "/")))
' "$TMP/dp-catalog.json" >/dev/null

"$LIST" "$hdmi_dir" 102 > "$TMP/hdmi-catalog.json"
jq -e --arg dir "$hdmi_dir" --arg shared "$hdmi_dir/shared-name.jpg" --arg only "$hdmi_dir/hdmi-only.webp" '
  .generation == 102 and .directory == $dir and .error == "" and
  (.items | length) == 2 and
  ([.items[].path] | sort) == ([$shared, $only] | sort) and
  all(.items[]; (.path | startswith($dir + "/")))
' "$TMP/hdmi-catalog.json" >/dev/null

# A broken monitor override is reported as an error. It must not silently
# display the global fallback catalogue, which would mislead the user.
"$LIST" "$monitor_root/missing-override" 103 > "$TMP/missing-monitor-override.json"
jq -e --arg expected "$monitor_root/missing-override" '
  .generation == 103 and .directory == $expected and
  .error == "directory-not-found" and (.items | length) == 0
' "$TMP/missing-monitor-override.json" >/dev/null
if jq -e --arg fallback "$global_dir/should-not-leak.jpg" \
      'any(.items[]; .path == $fallback)' \
      "$TMP/missing-monitor-override.json" >/dev/null; then
    echo 'A missing per-monitor override must not leak the global fallback catalogue' >&2
    exit 1
fi

echo 'Per-monitor wallpaper catalogues: connector directories stay isolated, preserve generation tags, and never silently fall back from a broken override: OK'

mkdir -p "$TMP/bin" "$TMP/empty-bin"
cat > "$TMP/bin/plasma-apply-wallpaperimage" <<'SH'
#!/usr/bin/env bash
printf 'plasma-all|%s\n' "$1" >> "$WALLPAPER_TEST_LOG"
SH
cat > "$TMP/bin/qdbus6" <<'SH'
#!/usr/bin/env bash
printf 'qdbus|%s\n' "$*" >> "$WALLPAPER_TEST_LOG"
printf 'WALLPAPER_SET_OK\n'
SH
cat > "$TMP/bin/swww" <<'SH'
#!/usr/bin/env bash
printf 'swww|%s\n' "$*" >> "$WALLPAPER_TEST_LOG"
SH
chmod +x "$TMP/bin/plasma-apply-wallpaperimage" "$TMP/bin/qdbus6" "$TMP/bin/swww"
touch "$TMP/image with spaces.jpg"

# KDE uses Plasma's connector-to-ScreenPool mapping. Deliberately pass a
# mismatching legacy positional hint: the generated Plasma script must target
# DP-2 by connector name, never by Quickshell's array index.
WALLPAPER_TEST_LOG="$TMP/backend.log" XDG_CURRENT_DESKTOP=KDE PATH="$TMP/bin:/usr/bin:/bin" \
    bash "$SET" "$TMP/image with spaces.jpg" DP-2 0 > "$TMP/plasma.out"
grep -Fq "qdbus|org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript" "$TMP/backend.log"
grep -Fq "var outputConnector = 'DP-2'" "$TMP/backend.log"
grep -Fq "Number(screenForConnector(outputConnector))" "$TMP/backend.log"
grep -Fq "desktopForScreen(targetScreenIndex)" "$TMP/backend.log"
grep -Fq "targetDesktop.writeConfig('Image'" "$TMP/backend.log"
grep -Fq "print('WALLPAPER_SET_OK')" "$TMP/backend.log"
if grep -Fq 'var targetScreenIndex = 0' "$TMP/backend.log"; then
    echo 'Plasma wallpaper targeting must not trust the positional Qt screen index' >&2
    exit 1
fi

# A second output with the opposite decoy index must still be resolved by its
# own stable connector, even when screen enumeration order is reversed.
: > "$TMP/backend.log"
WALLPAPER_TEST_LOG="$TMP/backend.log" XDG_CURRENT_DESKTOP=KDE PATH="$TMP/bin:/usr/bin:/bin" \
    bash "$SET" "$TMP/image with spaces.jpg" HDMI-A-3 1 > "$TMP/plasma-second.out"
grep -Fq "var outputConnector = 'HDMI-A-3'" "$TMP/backend.log"
grep -Fq "Number(screenForConnector(outputConnector))" "$TMP/backend.log"

# If an output disappears after selection but before Plasma processes the
# request, the backend must report a target-resolution error. It must never
# guess another screen or fall back to the all-screen helper.
mkdir -p "$TMP/missing-output-bin"
cat > "$TMP/missing-output-bin/qdbus6" <<'SH'
#!/usr/bin/env bash
printf 'WALLPAPER_SET_ERROR: target output connector was not found: %s\n' 'HDMI-A-3'
SH
chmod +x "$TMP/missing-output-bin/qdbus6"
: > "$TMP/backend.log"
set +e
WALLPAPER_TEST_LOG="$TMP/backend.log" XDG_CURRENT_DESKTOP=KDE \
    PATH="$TMP/missing-output-bin:$TMP/bin:/usr/bin:/bin" \
    bash "$SET" "$TMP/image with spaces.jpg" HDMI-A-3 0 > "$TMP/missing-output.out" 2> "$TMP/missing-output.err"
status=$?
set -e
[[ "$status" -eq 1 ]]
grep -Fq 'target output connector was not found: HDMI-A-3' "$TMP/missing-output.err"
grep -Fq 'Plasma did not confirm the selected monitor update' "$TMP/missing-output.err"
if grep -Fq 'plasma-all|' "$TMP/backend.log"; then
    echo 'A disconnected Plasma connector must not fall back to all-screen wallpaper application' >&2
    exit 1
fi
echo 'Wallpaper disconnect race: unavailable Plasma connector is rejected without positional or all-screen fallback: OK'

# Quotes and URL-reserved characters in filenames must remain inside the
# JavaScript string and be encoded by Plasma's script before config is written.
special_image="$TMP/image with 'quotes' #1.jpg"
touch "$special_image"
: > "$TMP/backend.log"
WALLPAPER_TEST_LOG="$TMP/backend.log" XDG_CURRENT_DESKTOP=KDE PATH="$TMP/bin:/usr/bin:/bin" \
    bash "$SET" "$special_image" DP-2 1 >/dev/null
grep -Fq "image with \\'quotes\\' #1.jpg" "$TMP/backend.log"
grep -Fq "encodeURIComponent(part)" "$TMP/backend.log"

if grep -Fq 'plasma-all|' "$TMP/backend.log"; then
    echo 'Plasma all-screen helper must not be called by per-monitor mode' >&2
    exit 1
fi

# Niri/swww receives the exact output selector, not a global all-output request.
# Simulate a KDE process still visible from the login session and stale KDE
# variables inherited by a Niri session. Explicit XDG_CURRENT_DESKTOP wins.
mkdir -p "$TMP/plasma-visible-bin"
cat > "$TMP/plasma-visible-bin/pgrep" <<'SH'
#!/usr/bin/env bash
[[ "${1-}" == "-x" && "${2-}" == "plasmashell" ]]
SH
chmod +x "$TMP/plasma-visible-bin/pgrep"
: > "$TMP/backend.log"
WALLPAPER_TEST_LOG="$TMP/backend.log" XDG_CURRENT_DESKTOP=niri XDG_SESSION_DESKTOP=plasma \
    KDE_FULL_SESSION=true KDE_SESSION_VERSION=6 \
    PATH="$TMP/plasma-visible-bin:$TMP/bin:/usr/bin:/bin" \
    bash "$SET" "$TMP/image with spaces.jpg" HDMI-A-1 1
 grep -Fq "swww|img --outputs HDMI-A-1 $TMP/image with spaces.jpg" "$TMP/backend.log"

# Shell metacharacters in a filename must remain a single argv value.
tricky_parent="$TMP/image.jpg; touch $TMP"
mkdir -p "$tricky_parent"
tricky_image="$tricky_parent/selected.png"
touch "$tricky_image"
rm -f "$TMP/selected.png"
: > "$TMP/backend.log"
WALLPAPER_TEST_LOG="$TMP/backend.log" XDG_CURRENT_DESKTOP=niri XDG_SESSION_DESKTOP=niri \
    KDE_FULL_SESSION=false KDE_SESSION_VERSION= PATH="$TMP/bin:/usr/bin:/bin" \
    bash "$SET" "$tricky_image" HDMI-A-1 1
grep -Fq "swww|img --outputs HDMI-A-1 $tricky_image" "$TMP/backend.log"
[[ ! -e "$TMP/selected.png" ]]

# KDE must fail safely when D-Bus tooling is unavailable instead of falling
# back to a command that overwrites every monitor.
mkdir -p "$TMP/plasma-only-bin"
cp "$TMP/bin/plasma-apply-wallpaperimage" "$TMP/plasma-only-bin/"
set +e
WALLPAPER_TEST_LOG="$TMP/backend.log" PATH="$TMP/plasma-only-bin" XDG_CURRENT_DESKTOP=KDE \
    /bin/bash "$SET" "$TMP/image with spaces.jpg" DP-2 1 2> "$TMP/no-qdbus.err"
status=$?
set -e
[[ "$status" -eq 127 ]]
grep -Fq 'refusing to change all screens' "$TMP/no-qdbus.err"
if grep -Fq 'plasma-all|' "$TMP/backend.log"; then
    echo 'Plasma must not fall back to its all-screen helper when qdbus is missing' >&2
    exit 1
fi

# Missing per-monitor backends must be reported explicitly.
set +e
PATH="$TMP/empty-bin" XDG_CURRENT_DESKTOP=niri XDG_SESSION_DESKTOP=niri \
    KDE_FULL_SESSION=false KDE_SESSION_VERSION= /bin/bash "$SET" "$TMP/image with spaces.jpg" HDMI-A-1 1 2> "$TMP/no-backend.err"
status=$?
set -e
[[ "$status" -eq 127 ]]
grep -Fq 'no per-monitor backend found' "$TMP/no-backend.err"

echo 'Wallpaper per-monitor backends (Plasma D-Bus/Niri swww outputs), argv-safe paths and safe missing-backend errors: OK'

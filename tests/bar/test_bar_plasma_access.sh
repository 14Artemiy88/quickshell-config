#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
HELPER="$ROOT/scripts/bar_plasma_access"
INSTALLER="$ROOT/install.sh"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/data" "$TMP/home"

cat > "$TMP/bin/quickshell-real" <<'MOCK'
#!/bin/sh
exit 0
MOCK
ln -s quickshell-real "$TMP/bin/quickshell"
cat > "$TMP/bin/kbuildsycoca6" <<'MOCK'
#!/bin/sh
printf '%s\n' "$*" >> "$KBUILD_LOG"
exit 0
MOCK
chmod +x "$TMP/bin/quickshell-real" "$TMP/bin/kbuildsycoca6"
export HOME="$TMP/home"
export XDG_DATA_HOME="$TMP/data"
export PATH="$TMP/bin:$PATH"
export KBUILD_LOG="$TMP/kbuild.log"

# Plasma installs a hidden desktop entry for the exact binary so KWin grants
# Quickshell's task-model client access to its restricted window-list protocol.
XDG_CURRENT_DESKTOP=KDE XDG_SESSION_TYPE=wayland "$HELPER" install > "$TMP/install.out"
DESKTOP="$XDG_DATA_HOME/applications/org.quickshell.widgets.desktop"
[[ -f "$DESKTOP" ]] || { echo 'Plasma permission desktop entry was not created' >&2; exit 1; }
qsw_assert_contains "$DESKTOP" 'NoDisplay=true' 'the KWin permission entry does not add a visible application launcher'
qsw_assert_contains "$DESKTOP" 'X-KDE-Wayland-Interfaces=org_kde_plasma_window_management' 'the restricted KWin window-management protocol is requested explicitly'
qsw_assert_contains "$DESKTOP" "Exec=\"$TMP/bin/quickshell-real\"" 'the desktop entry resolves a Quickshell symlink to the actual executable'
[[ "$(stat -c '%a' "$DESKTOP")" == 644 ]] || { echo 'permission desktop entry must be world-readable but not writable' >&2; exit 1; }
qsw_assert_contains "$KBUILD_LOG" '--noincremental' 'KDE service metadata is refreshed after installing the permission entry'

# Re-running install is idempotent, and status reports the installed target.
XDG_CURRENT_DESKTOP=Plasma "$HELPER" install >/dev/null
"$HELPER" status > "$TMP/status.out"
qsw_assert_contains "$TMP/status.out" 'installed:' 'permission status reports an installed entry'

# Other desktops are unaffected by the optional Plasma backend.
OTHER_DATA="$TMP/other-data"
XDG_DATA_HOME="$OTHER_DATA" XDG_CURRENT_DESKTOP=niri XDG_SESSION_DESKTOP=niri KDE_FULL_SESSION=false "$HELPER" install
[[ ! -e "$OTHER_DATA/applications/org.quickshell.widgets.desktop" ]] || {
    echo 'non-KDE session unexpectedly installed the Plasma permission entry' >&2; exit 1;
}

# Explicit removal revokes the extra KWin protocol grant.
"$HELPER" remove >/dev/null
[[ ! -e "$DESKTOP" ]] || { echo 'permission desktop entry was not removed' >&2; exit 1; }

# Missing executable is actionable and must not leave a partial desktop file.
if QUICKSHELL_BIN="$TMP/missing-quickshell" XDG_CURRENT_DESKTOP=KDE "$HELPER" install >"$TMP/missing.out" 2>&1; then
    echo 'permission setup unexpectedly succeeded without a Quickshell executable' >&2
    exit 1
fi
[[ ! -e "$DESKTOP" ]] || { echo 'failed permission setup left a partial desktop entry' >&2; exit 1; }
qsw_assert_contains "$TMP/missing.out" 'not executable' 'missing Quickshell binary produces a safe actionable diagnostic'

qsw_assert_contains "$INSTALLER" 'bar_plasma_access" install' 'the standard project installer invokes the Plasma permission helper'
bash -n "$HELPER" "$INSTALLER"
printf 'Bar Plasma window-list access: hidden desktop registration, KService refresh, non-KDE no-op, status and revoke: OK\n'

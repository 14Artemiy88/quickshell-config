#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
HELPER="$ROOT/scripts/activate-notification-window"
FOCUS_HELPER="$ROOT/scripts/focus-telegram-composer"
QML="$ROOT/components/notifications/Notifications.qml"
JS="$ROOT/js/notifications/NotificationActivation.js"
SUITE="$ROOT/tests/qml/notifications/sender_activation.qml"

[[ -x "$HELPER" ]] || { echo 'KWin notification activation helper is missing or not executable' >&2; exit 1; }
[[ -x "$FOCUS_HELPER" ]] || { echo 'Telegram composer focus helper is missing or not executable' >&2; exit 1; }
qsw_assert_contains "$QML" 'function requestNotificationWindowActivation(notification, desktopEntry)' 'notification click requests a best-effort KWin window activation'
qsw_assert_contains "$QML" 'root.requestNotificationWindowActivation(notification, windowEntry)' 'window activation follows a successful protocol/default or generic activation'
qsw_assert_before "$QML" 'if (!activation.success) return false' 'if (raiseAfterAction)' 'failed notification activation never requests a post-action window raise'
qsw_assert_before "$QML" 'root.requestTelegramWindowActivationBeforeDefaultAction(' 'return root.finishNotificationActivation(notification, defaultAction, desktopEntry, true)' 'Telegram queues the pre-action raise before the ordinary fallback path'
qsw_assert_contains "$QML" 'onExited: root.handleNotificationWindowActivationFinished()' 'Telegram default action runs after the serialized KWin helper exits'
qsw_assert_contains "$QML" 'focusTelegramComposer === true && activation.source === "default"' 'composer focus is requested only after a successful Telegram protocol action'
qsw_assert_contains "$QML" 'Quickshell.shellDir + "/scripts/focus-telegram-composer"' 'Telegram composer focus uses a dedicated optional helper'
qsw_assert_contains "$QML" 'onExited: root.startNextTelegramComposerFocusRequest()' 'Telegram composer focus requests are serialized'
qsw_assert_contains "$FOCUS_HELPER" 'wtype -k Escape' 'Wayland workaround exits Telegram search with Escape'
qsw_assert_contains "$FOCUS_HELPER" 'pgrep -x ydotoold' 'ydotool fallback is used only when its daemon is already running'
qsw_assert_contains "$FOCUS_HELPER" 'XDG_CURRENT_DESKTOP' 'Telegram key injection is KDE-session-only'
qsw_assert_contains "$FOCUS_HELPER" 'XDG_SESSION_TYPE' 'Telegram key injection is Wayland-session-only'
qsw_assert_contains "$FOCUS_HELPER" 'sleep 0.22' 'Telegram deep-link has time to settle before composer focus is changed'

qsw_assert_contains "$QML" 'if (queue.length >= 4)' 'pending KWin activation requests stay bounded without dropping queued actions'
qsw_assert_contains "$QML" 'root.activeNotificationWindowActivationRequest = request' 'serialized KWin bridge retains the active request'
qsw_assert_contains "$QML" 'root.finishNotificationActivation(' 'Telegram default action is deferred until the KWin bridge exits'
qsw_assert_contains "$QML" 'Quickshell.shellDir + "/scripts/activate-notification-window"' 'QML starts the dedicated KWin bridge'
qsw_assert_contains "$QML" 'id: notificationWindowActivationProcess' 'KWin bridge is serialized through one Process'
qsw_assert_contains "$JS" 'function windowActivationIdentifiers(notification, desktopEntry)' 'only stable application identities are passed to KWin'
qsw_assert_not_contains "$JS" 'startupWmClass' 'resolver does not access a non-existent DesktopEntry property'
IDENTITY_HELPER="$(mktemp)"
sed -n '/function windowActivationIdentifiers(notification, desktopEntry)/,/^}/p' "$JS" > "$IDENTITY_HELPER"
qsw_assert_not_contains "$IDENTITY_HELPER" 'notification.appName' 'display names are not used as window identities'
qsw_assert_contains "$HELPER" 'workspace.stackingOrder' 'KWin 6 managed-window enumeration uses the documented stacking order'
qsw_assert_not_contains "$HELPER" 'workspace.windowList()' 'KWin bridge does not rely on a legacy/unverified window-list method'
qsw_assert_contains "$HELPER" 'workspace.activeWindow = target' 'matching application window is raised through KWin normal activation'
qsw_assert_contains "$HELPER" 'window.desktopFileName, window.resourceClass, window.resourceName' 'window matching checks exact KWin application identities'
qsw_assert_contains "$HELPER" 'is_kde_session || exit 0' 'bridge is a no-op outside KDE Plasma'
qsw_assert_delimiter_balance "$QML" 'Notifications QML delimiters'
qsw_assert_delimiter_balance "$JS" 'Notification activation JS delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Notification sender QML suite delimiters'

bash -n "$HELPER"
bash -n "$FOCUS_HELPER"

TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"; rm -f -- "$IDENTITY_HELPER"' EXIT
mkdir -p "$TMP/bin" "$TMP/no-injector" "$TMP/runtime"
cat > "$TMP/bin/qdbus6" <<'MOCK_QDBUS'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$QDBUS_LOG"
if [[ "${3:-}" == "loadScript" ]]; then
    cp -- "$4" "$CAPTURED_KWIN_SCRIPT"
    printf '23\n'
fi
MOCK_QDBUS
cat > "$TMP/bin/sleep" <<'MOCK_SLEEP'
#!/usr/bin/env bash
exit 0
MOCK_SLEEP
cat > "$TMP/no-injector/sleep" <<'MOCK_SLEEP_NO_INJECTOR'
#!/usr/bin/env bash
exit 0
MOCK_SLEEP_NO_INJECTOR
chmod +x "$TMP/bin/qdbus6" "$TMP/bin/sleep" "$TMP/no-injector/sleep"
ln -s "$(command -v bash)" "$TMP/no-injector/bash"

export QDBUS_LOG="$TMP/qdbus.log"
export CAPTURED_KWIN_SCRIPT="$TMP/captured-kwin.js"
export XDG_RUNTIME_DIR="$TMP/runtime"
export PATH="$TMP/bin:/usr/bin:/bin"

# A KDE session loads and runs the transient KWin script, then unloads it.
XDG_CURRENT_DESKTOP="KDE" "$HELPER" org.telegram.desktop TelegramDesktop 'unsafe;identifier' 
[[ -s "$QDBUS_LOG" ]] || { echo 'KWin D-Bus calls were not recorded for a KDE session' >&2; exit 1; }
qsw_assert_contains "$QDBUS_LOG" 'org.kde.KWin /Scripting loadScript' 'KWin script is loaded through its scripting service'
qsw_assert_contains "$QDBUS_LOG" 'org.kde.KWin /Scripting/Script23 run' 'loaded KWin script is executed'
qsw_assert_contains "$QDBUS_LOG" 'org.kde.KWin /Scripting unloadScript' 'transient KWin script is unloaded'
qsw_assert_contains "$CAPTURED_KWIN_SCRIPT" '"org.telegram","TelegramDesktop"' 'only validated exact identifiers enter the KWin script'
qsw_assert_contains "$CAPTURED_KWIN_SCRIPT" 'var normalizedTargetIdentifiers = targetIdentifiers.map(normalizeWindowIdentity);' 'startupClass and KWin window IDs use the same case normalization'
qsw_assert_contains "$CAPTURED_KWIN_SCRIPT" 'normalizedTargetIdentifiers.indexOf(normalized) >= 0' 'application identity matching stays exact after normalization'
qsw_assert_contains "$CAPTURED_KWIN_SCRIPT" 'workspace.stackingOrder' 'KWin script enumerates currently managed windows'
qsw_assert_contains "$CAPTURED_KWIN_SCRIPT" 'workspace.activeWindow = target' 'KWin script requests normal window activation'
qsw_assert_not_contains "$CAPTURED_KWIN_SCRIPT" 'unsafe;identifier' 'untrusted identifier text cannot inject KWin JavaScript'

# Outside KDE the helper exits quietly without making D-Bus calls.
: > "$QDBUS_LOG"
XDG_CURRENT_DESKTOP="GNOME" KDE_FULL_SESSION="false" "$HELPER" org.telegram.desktop
[[ ! -s "$QDBUS_LOG" ]] || { echo 'KWin D-Bus bridge ran outside KDE' >&2; exit 1; }

# Invalid identities are discarded before contacting KWin.
: > "$QDBUS_LOG"
XDG_CURRENT_DESKTOP="KDE" "$HELPER" 'Telegram Desktop' '../org.telegram.desktop' 'bad;value'
[[ ! -s "$QDBUS_LOG" ]] || { echo 'invalid window identity unexpectedly reached KWin' >&2; exit 1; }

# The Telegram composer workaround uses Escape only in KDE Wayland and only
# through an optional injector. Verify both available paths and safe no-op cases.
FOCUS_LOG="$TMP/focus.log"
cat > "$TMP/bin/wtype" <<'MOCK_WTYPE'
#!/usr/bin/env bash
printf 'wtype:%s\n' "$*" >> "$FOCUS_LOG"
exit "${MOCK_WTYPE_EXIT:-0}"
MOCK_WTYPE
cat > "$TMP/bin/ydotool" <<'MOCK_YDOTOOL'
#!/usr/bin/env bash
printf 'ydotool:%s\n' "$*" >> "$FOCUS_LOG"
MOCK_YDOTOOL
cat > "$TMP/bin/pgrep" <<'MOCK_PGREP'
#!/usr/bin/env bash
[[ "${1:-}" == "-x" && "${2:-}" == "ydotoold" ]]
MOCK_PGREP
chmod +x "$TMP/bin/wtype" "$TMP/bin/ydotool" "$TMP/bin/pgrep"
export FOCUS_LOG

: > "$FOCUS_LOG"
XDG_CURRENT_DESKTOP="KDE" XDG_SESSION_TYPE="wayland" MOCK_WTYPE_EXIT=0 "$FOCUS_HELPER"
qsw_assert_contains "$FOCUS_LOG" 'wtype:-k Escape' 'Wayland Escape is sent through wtype when available'
qsw_assert_not_contains "$FOCUS_LOG" 'ydotool:' 'successful wtype does not also send a duplicate key'

: > "$FOCUS_LOG"
XDG_CURRENT_DESKTOP="KDE" XDG_SESSION_TYPE="wayland" MOCK_WTYPE_EXIT=1 "$FOCUS_HELPER"
qsw_assert_contains "$FOCUS_LOG" 'ydotool:key 1:1 1:0' 'running ydotoold is the fallback when wtype fails'

: > "$FOCUS_LOG"
XDG_CURRENT_DESKTOP="GNOME" KDE_FULL_SESSION="false" XDG_SESSION_TYPE="wayland" MOCK_WTYPE_EXIT=0 "$FOCUS_HELPER"
[[ ! -s "$FOCUS_LOG" ]] || { echo 'Telegram key injection ran outside KDE' >&2; exit 1; }

: > "$FOCUS_LOG"
XDG_CURRENT_DESKTOP="KDE" XDG_SESSION_TYPE="x11" MOCK_WTYPE_EXIT=0 "$FOCUS_HELPER"
[[ ! -s "$FOCUS_LOG" ]] || { echo 'Telegram Wayland key injection ran in X11' >&2; exit 1; }

: > "$FOCUS_LOG"
PATH="$TMP/no-injector" XDG_CURRENT_DESKTOP="KDE" XDG_SESSION_TYPE="wayland" "$FOCUS_HELPER"
[[ ! -s "$FOCUS_LOG" ]] || { echo 'Telegram focus helper did not safely no-op without an injector' >&2; exit 1; }

echo 'KWin notification-window activation bridge: KDE gating, exact IDs, script lifecycle, and injection guards: OK'

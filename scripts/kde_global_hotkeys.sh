#!/usr/bin/env bash
set -euo pipefail

# Register the shell-level actions with KDE's KGlobalAccel service.
# The active bindings remain owned by the project's sparse profile config.
# NoAutoloading keeps the active profile as the source of truth; SetPresent
# tells KGlobalAccel that the selected action is active in this manager.

BUSCTL_BIN="${BUSCTL:-busctl}"
SERVICE="org.kde.kglobalaccel"
OBJECT="/kglobalaccel"
INTERFACE="org.kde.KGlobalAccel"
COMPONENT="quickshell_widgets"
COMPONENT_LABEL="Quickshell Widgets"
FLAGS=6 # SetPresent (2) | NoAutoloading (4)

ACTIONS=(
    "toggle_launcher|Показать или скрыть Launcher"
    "open_dashboard|Открыть Dashboard"
    "open_settings|Открыть настройки"
    "toggle_dnd|Переключить режим Не беспокоить"
    "toggle_power_window|Открыть или скрыть окно питания"
)

fail_backend() {
    printf 'BACKEND|ERROR|%s\n' "$1"
}

bus_call() {
    # Bound each individual D-Bus method call. The QML manager also enforces
    # an operation-wide deadline and terminates this helper if the sequence
    # as a whole stops making progress.
    "$BUSCTL_BIN" --timeout=2 --user call "$SERVICE" "$OBJECT" "$INTERFACE" "$@"
}

action_id_args() {
    local unique="$1" label="$2"
    printf '%s\n' "$COMPONENT" "$unique" "$COMPONENT_LABEL" "$label"
}

# The profile stores one single-chord shortcut per action. Use KGlobalAccel's
# long-standing setShortcut(ai) D-Bus entry point instead of serializing the
# newer nested QList<QKeySequence> a(ai) type by hand. KDE still exposes this
# API for compatibility, and one combined Qt key code maps directly to one
# QList<int> entry.
shortcut_state() {
    local response="$1" expected="$2"
    awk -v expected="$expected" '
        $1 != "ai" { next }
        {
            entries = $2 + 0
            if (entries == 0) { print "EMPTY"; exit }
            if (entries != 1) { print "DIFFERENT"; exit }
            if ($3 + 0 == expected) print "MATCH"
            else print "DIFFERENT"
            exit
        }
    ' <<< "$response"
}

sanitize_dbus_error() {
    local detail="$1"
    detail="${detail//$'\r'/ }"
    detail="${detail//$'\n'/ }"
    detail="${detail//|/ }"
    detail="${detail#${detail%%[![:space:]]*}}"
    detail="${detail%${detail##*[![:space:]]}}"
    printf '%s' "${detail:0:240}"
}

mode="${1:-register}"
shift || true
request_id=0
instance_token=""
action_filter=""
legacy_filtered_four_codes=0
guarded_owner=0
if [[ "$mode" == "suspend" && "$#" -eq 2 && "${1:-}" =~ ^[0-9]+$ \
        && "${2:-}" =~ ^[A-Za-z0-9._:-]{1,128}$ ]]; then
    request_id="$1"
    instance_token="$2"
    guarded_owner=1
    shift 2
elif [[ "$mode" == "suspend" && "$#" -eq 1 && "${1:-}" =~ ^[0-9]+$ ]]; then
    request_id="$1"
    shift
elif [[ "$mode" == "register" && "$#" -eq 8 && "${1:-}" =~ ^[0-9]+$ \
        && "${2:-}" =~ ^[A-Za-z0-9._:-]{1,128}$ \
        && "${8:-}" =~ ^(toggle_launcher|open_dashboard|open_settings|toggle_dnd|toggle_power_window)(,(toggle_launcher|open_dashboard|open_settings|toggle_dnd|toggle_power_window))*$ ]]; then
    request_id="$1"
    instance_token="$2"
    action_filter="$8"
    guarded_owner=1
    shift 2
elif [[ "$mode" == "register" && "$#" -eq 7 && "${1:-}" =~ ^[0-9]+$ \
        && "${2:-}" =~ ^[A-Za-z0-9._:-]{1,128}$ \
        && "${7:-}" =~ ^[0-9]+$ ]]; then
    request_id="$1"
    instance_token="$2"
    guarded_owner=1
    shift 2
elif [[ "$mode" == "register" && "$#" -eq 7 && "${1:-}" =~ ^[0-9]+$ \
        && "${2:-}" =~ ^[A-Za-z0-9._:-]{1,128}$ \
        && "${7:-}" =~ ^(toggle_launcher|open_dashboard|open_settings|toggle_dnd)(,(toggle_launcher|open_dashboard|open_settings|toggle_dnd))*$ ]]; then
    # Backward-compatible filtered registration from the previous four-action protocol.
    request_id="$1"
    instance_token="$2"
    action_filter="$7"
    legacy_filtered_four_codes=1
    guarded_owner=1
    shift 2
elif [[ "$mode" == "register" && "$#" -eq 6 && "${1:-}" =~ ^[0-9]+$ \
        && "${2:-}" =~ ^[A-Za-z0-9._:-]{1,128}$ ]]; then
    request_id="$1"
    instance_token="$2"
    guarded_owner=1
    shift 2
elif [[ "$mode" == "register" && "$#" -eq 5 && "${1:-}" =~ ^[0-9]+$ ]]; then
    request_id="$1"
    shift
fi
printf 'REQUEST|%s\n' "$request_id"

# Quickshell may restart before an execDetached shutdown request from the
# previous instance has completed. Serialize guarded register/suspend calls
# and bind suspension to the exact manager instance that currently owns the
# component. A stale shutdown then cannot deactivate a newer registration.
owner_file=""
if [[ "$guarded_owner" -eq 1 ]]; then
    if ! command -v flock >/dev/null 2>&1; then
        fail_backend "flock не найден; невозможно безопасно согласовать владельца глобальных сочетаний"
        exit 0
    fi
    runtime_root="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}"
    owner_dir="$runtime_root/quickshell-widgets-kde-hotkeys-${UID:-$(id -u)}"
    umask 077
    if [[ -L "$owner_dir" ]]; then
        fail_backend "каталог состояния владельца глобальных сочетаний не может быть символической ссылкой"
        exit 0
    fi
    if ! mkdir -p "$owner_dir"; then
        fail_backend "не удалось создать каталог состояния владельца глобальных сочетаний"
        exit 0
    fi
    owner_dir_uid="$(stat -c '%u' "$owner_dir" 2>/dev/null || true)"
    if [[ -L "$owner_dir" || ! -d "$owner_dir" || "$owner_dir_uid" != "${UID:-$(id -u)}" ]] \
            || ! chmod 700 "$owner_dir"; then
        fail_backend "каталог состояния владельца глобальных сочетаний имеет небезопасные права или владельца"
        exit 0
    fi
    owner_file="$owner_dir/owner"
    exec 9>>"$owner_dir/lock"
    if ! flock -x 9; then
        fail_backend "не удалось заблокировать состояние владельца глобальных сочетаний"
        exit 0
    fi
    if [[ "$mode" == "register" ]]; then
        owner_tmp="$owner_file.tmp.$$"
        if ! printf '%s\n' "$instance_token" > "$owner_tmp" || ! mv -f "$owner_tmp" "$owner_file"; then
            rm -f -- "$owner_tmp"
            fail_backend "не удалось обновить владельца глобальных сочетаний"
            exit 0
        fi
    elif [[ "$mode" == "suspend" ]]; then
        active_token=""
        if [[ -r "$owner_file" ]]; then
            IFS= read -r active_token < "$owner_file" || true
        fi
        if [[ "$active_token" != "$instance_token" ]]; then
            printf 'STATUS|SKIPPED|STALE_OWNER\n'
            exit 0
        fi
    fi
fi

if ! command -v "$BUSCTL_BIN" >/dev/null 2>&1; then
    fail_backend "busctl не найден"
    exit 0
fi

if [[ "$mode" == "suspend" ]]; then
    suspend_failed=0
    for entry in "${ACTIONS[@]}"; do
        IFS='|' read -r unique label <<< "$entry"
        mapfile -t id_args < <(action_id_args "$unique" "$label")
        if ! bus_call setInactive as 4 "${id_args[@]}" >/dev/null 2>&1; then
            # Teardown is best-effort: one unavailable action must not prevent
            # attempts to deactivate the remaining global shortcuts. Keep the
            # owner marker on any partial failure so this shutdown is never
            # mistaken for a completed suspension.
            fail_backend "KGlobalAccel не принял setInactive для $unique"
            suspend_failed=1
        fi
    done
    if (( suspend_failed )); then
        printf 'STATUS|PARTIAL_SUSPEND\n'
        exit 1
    fi
    if [[ "$guarded_owner" -eq 1 && -n "$owner_file" ]]; then
        rm -f -- "$owner_file"
    fi
    printf 'STATUS|SUSPENDED\n'
    exit 0
fi

if [[ "$mode" != "register" ]]; then
    fail_backend "неизвестный режим"
    exit 0
fi

fifth_code="${5:-0}"
if [[ "$legacy_filtered_four_codes" -eq 1 ]]; then
    fifth_code=0
fi
codes=("${1:-0}" "${2:-0}" "${3:-0}" "${4:-0}" "$fifth_code")
if [[ "${#codes[@]}" -ne "${#ACTIONS[@]}" ]]; then
    fail_backend "неверное число сочетаний"
    exit 0
fi

registration_error=0
for i in "${!ACTIONS[@]}"; do
    entry="${ACTIONS[$i]}"
    IFS='|' read -r unique label <<< "$entry"
    if [[ -n "$action_filter" && ",$action_filter," != *",$unique,"* ]]; then
        continue
    fi
    code="${codes[$i]}"
    if [[ ! "$code" =~ ^[0-9]+$ ]]; then
        printf 'RESULT|%s|ERROR|invalid-key-code\n' "$unique"
        registration_error=1
        continue
    fi

    mapfile -t id_args < <(action_id_args "$unique" "$label")
    # doRegister prepares the component/action. Its error is not authoritative
    # when the action already exists; setShortcut below performs the actual
    # assignment and its returned key list is the authoritative result.
    bus_call doRegister as 4 "${id_args[@]}" >/dev/null 2>&1 || true

    # The stored binding is one chord, represented by one Qt combined key code.
    # The legacy D-Bus method accepts this directly as ai, avoiding the nested
    # QKeySequence a(ai) marshalling path which has caused failures/crashes in
    # some KGlobalAccel builds.
    if [[ "$code" -eq 0 ]]; then
        if ! response="$(bus_call setShortcut 'asaiu' 4 "${id_args[@]}" 0 "$FLAGS" 2>&1)"; then
            detail="$(sanitize_dbus_error "$response")"
            printf 'RESULT|%s|ERROR|clear-failed|%s\n' "$unique" "$detail"
            registration_error=1
            continue
        fi
        if [[ "$(shortcut_state "$response" 0)" == "EMPTY" ]]; then
            printf 'RESULT|%s|DISABLED|0\n' "$unique"
        else
            printf 'RESULT|%s|ERROR|clear-failed|unexpected-return\n' "$unique"
            registration_error=1
        fi
        continue
    fi

    if ! response="$(bus_call setShortcut 'asaiu' 4 "${id_args[@]}" 1 "$code" "$FLAGS" 2>&1)"; then
        detail="$(sanitize_dbus_error "$response")"
        printf 'RESULT|%s|ERROR|registration-failed|%s\n' "$unique" "$detail"
        registration_error=1
        continue
    fi
    returned_state="$(shortcut_state "$response" "$code")"
    if [[ "$returned_state" == "MATCH" ]]; then
        printf 'RESULT|%s|OK|%s\n' "$unique" "$code"
    elif [[ "$returned_state" == "EMPTY" ]]; then
        printf 'RESULT|%s|CONFLICT|%s\n' "$unique" "$code"
    else
        printf 'RESULT|%s|ERROR|registration-failed|unexpected-return\n' "$unique"
        registration_error=1
    fi
done

component_path="$(bus_call getComponent s "$COMPONENT" 2>/dev/null || true)"
component_path="$(sed -n 's/^o "\([^"]*\)"$/\1/p' <<< "$component_path")"
if [[ -n "$component_path" ]]; then
    printf 'PATH|%s\n' "$component_path"
else
    fail_backend "не удалось получить D-Bus component path"
    registration_error=1
fi

exit "$registration_error"

#!/usr/bin/env bash
set -euo pipefail

# Register the four shell-level actions with KDE's KGlobalAccel service.
# The active bindings remain owned by the project's sparse profile config;
# NoAutoloading prevents a stale KDE-side value from overriding that source.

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

mode="${1:-register}"
shift || true
request_id=0
instance_token=""
action_filter=""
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
elif [[ "$mode" == "register" && "$#" -eq 7 && "${1:-}" =~ ^[0-9]+$ \
        && "${2:-}" =~ ^[A-Za-z0-9._:-]{1,128}$ \
        && "${7:-}" =~ ^(toggle_launcher|open_dashboard|open_settings|toggle_dnd)(,(toggle_launcher|open_dashboard|open_settings|toggle_dnd))*$ ]]; then
    request_id="$1"
    instance_token="$2"
    action_filter="$7"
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
    exec 9>"$owner_dir/lock"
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
    for entry in "${ACTIONS[@]}"; do
        IFS='|' read -r unique label <<< "$entry"
        mapfile -t id_args < <(action_id_args "$unique" "$label")
        if ! bus_call setInactive as 4 "${id_args[@]}" >/dev/null 2>&1; then
            fail_backend "KGlobalAccel не принял setInactive для $unique"
            exit 0
        fi
    done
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

codes=("${1:-0}" "${2:-0}" "${3:-0}" "${4:-0}")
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
    if ! bus_call doRegister as 4 "${id_args[@]}" >/dev/null 2>&1; then
        printf 'RESULT|%s|ERROR|register-failed\n' "$unique"
        registration_error=1
        continue
    fi

    if [[ "$code" -eq 0 ]]; then
        response="$(bus_call setShortcutKeys 'asa(ai)u' 4 "${id_args[@]}" 0 "$FLAGS" 2>/dev/null || true)"
        if [[ "$response" == "a(ai) 0" ]]; then
            printf 'RESULT|%s|DISABLED|0\n' "$unique"
        else
            printf 'RESULT|%s|ERROR|clear-failed\n' "$unique"
            registration_error=1
        fi
        continue
    fi

    response="$(bus_call setShortcutKeys 'asa(ai)u' 4 "${id_args[@]}" 1 1 "$code" "$FLAGS" 2>/dev/null || true)"
    returned="$(awk '$1 == "a(ai)" { if ($2 == 1 && $3 == 1) print $4; else if ($2 == 0) print 0; }' <<< "$response")"
    if [[ "$returned" == "$code" ]]; then
        printf 'RESULT|%s|OK|%s\n' "$unique" "$code"
    elif [[ "$returned" == "0" ]]; then
        printf 'RESULT|%s|CONFLICT|%s\n' "$unique" "$code"
    else
        printf 'RESULT|%s|ERROR|registration-failed\n' "$unique"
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

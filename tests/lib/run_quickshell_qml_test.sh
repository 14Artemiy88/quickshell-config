#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
usage() {
    printf 'Usage: %s --resolve | <qml-test-file>\n' "$0" >&2
}

# Optional local/CI gate: set QSW_REQUIRE_QUICKSHELL=1 when validating a
# migration on the target Plasma host. In this mode, missing runtime/tooling is
# a hard failure instead of a successful SKIP (77).
unavailable() {
    local message="$1"
    printf '%s\n' "$message" >&2
    if [[ "${QSW_REQUIRE_QUICKSHELL:-0}" == 1 ]]; then
        return 1
    fi
    return 77
}

resolve_quickshell() {
    local requested="${QUICKSHELL_BIN:-}"
    if [[ -n "$requested" ]]; then
        if [[ "$requested" == */* ]]; then
            [[ -x "$requested" ]] || return 1
            printf '%s\n' "$requested"
        else
            command -v -- "$requested" || return 1
        fi
        return 0
    fi
    if command -v quickshell >/dev/null 2>&1; then
        command -v quickshell
    elif command -v qs >/dev/null 2>&1; then
        command -v qs
    else
        return 1
    fi
}

if (($# == 1)) && [[ "$1" == --resolve ]]; then
    if ! binary="$(resolve_quickshell)"; then
        unavailable 'Quickshell runtime unavailable (looked for quickshell or qs)'
        exit $?
    fi
    command -v timeout >/dev/null 2>&1 || {
        unavailable 'timeout utility is required to bound QML test execution'
        exit $?
    }
    printf '%s\n' "$binary"
    exit 0
fi

if (($# != 1)); then
    usage
    exit 2
fi

qml_test="$1"
[[ -f "$qml_test" ]] || {
    printf 'QML test file does not exist: %s\n' "$qml_test" >&2
    exit 2
}
qml_test_dir="$(cd -- "$(dirname -- "$qml_test")" && pwd -P)" || {
    printf 'Cannot resolve QML test directory: %s\n' "$qml_test" >&2
    exit 2
}
qml_test="$qml_test_dir/$(basename -- "$qml_test")"

if ! binary="$(resolve_quickshell)"; then
    unavailable 'Quickshell runtime unavailable (looked for quickshell or qs)'
    exit $?
fi
command -v timeout >/dev/null 2>&1 || {
    unavailable 'timeout utility is required to bound QML test execution'
    exit $?
}

qml_timeout_seconds="${QSW_QML_TIMEOUT_SECONDS:-20}"
[[ "$qml_timeout_seconds" =~ ^[1-9][0-9]*$ ]] || {
    printf 'QSW_QML_TIMEOUT_SECONDS must be a positive integer: %s\n' "$qml_timeout_seconds" >&2
    exit 2
}

log_file="$(mktemp)"
stage_dir=""
runtime_pid=""

process_running() {
    local state
    state="$(ps -o stat= -p "$1" 2>/dev/null || true)"
    [[ -n "$state" && "$state" != Z* && "$state" != X* ]]
}

stop_runtime() {
    local pid="$1"
    if ! process_running "$pid"; then
        return 0
    fi

    # Quickshell's own IPC shutdown is preferred over SIGTERM. The explicit PID
    # selector is important because a user's normal shell may also be running.
    if ! timeout --signal=TERM --kill-after=1s 4s \
        "$binary" kill --pid "$pid" >/dev/null 2>&1; then
        kill -TERM "$pid" 2>/dev/null || true
    fi

    for ((attempt = 0; attempt < 40; attempt++)); do
        process_running "$pid" || return 0
        sleep 0.1
    done

    kill -KILL "$pid" 2>/dev/null || true
    return 1
}

cleanup() {
    if [[ -n "${runtime_pid:-}" ]] && process_running "$runtime_pid"; then
        # Reuse the PID-scoped shutdown path on EXIT as well as after a normal
        # result marker. This covers TERM/INT/HUP and unexpected runner exits.
        stop_runtime "$runtime_pid" || true
    fi
    rm -f -- "$log_file"
    if [[ -n "$stage_dir" && -d "$stage_dir" ]]; then
        rm -rf -- "$stage_dir"
    fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

# Quickshell treats the directory containing a standalone --path QML file as
# the config root. The feature suites live under tests/qml/<subsystem>/
# and intentionally read/import project files three levels above that folder.
# Quickshell blocks those escaping qs: URLs as qrc:/qs-blackhole. Stage the
# project as a normal config directory instead, keeping every imported file
# below one config root while preserving the suites' original relative layout.
stage_dir="$(mktemp -d "${TMPDIR:-/tmp}/qsw-qml-test.XXXXXX")"

# The staging path is embedded in a generated QML string inside a sed
# replacement. Escape it for both QML string syntax and sed replacement syntax
# so TMPDIR values containing spaces, quotes, ampersands, or the delimiter work.
escape_stage_path_for_sed() {
    local value="$1"
    value=${value//\\/\\\\}
    value=${value//\"/\\\"}
    value=${value//\\/\\\\}
    value=${value//&/\\&}
    value=${value//#/\\#}
    printf '%s' "$value"
}
stage_dir_sed="$(escape_stage_path_for_sed "$stage_dir")"

if ! tar -C "$ROOT" \
    --exclude='./.git' \
    --exclude='./node_modules' \
    --exclude='./.qmlcache' \
    --exclude='./__pycache__' \
    --exclude='./build' \
    --exclude='./dist' \
    --exclude='./target' \
    --exclude='./settings.json' \
    --exclude='./profiles.json' \
    --exclude='./secrets.json' \
    --exclude='./.secrets.json*' \
    -cf - . | tar -C "$stage_dir" -xf -; then
    printf 'Failed to stage the project for QML test: %s\n' "$ROOT" >&2
    exit 1
fi
[[ -f "$stage_dir/shell.qml" ]] || {
    printf 'Project shell.qml is missing from QML test staging root: %s\n' "$ROOT" >&2
    exit 1
}
mv -- "$stage_dir/shell.qml" "$stage_dir/project-shell.qml"

# Rebase paths from the original test directory onto the staged config root.
# The original shell source is renamed because the generated test entrypoint
# must occupy shell.qml for Quickshell's folder-based --path mode.
# Feature suites import the shared assertion helper through ../lib; source and
# FileView paths retain their project-relative depth.
relative_test="${qml_test#"$ROOT"/}"
if [[ "$relative_test" != "$qml_test" && "$relative_test" == */* ]]; then
    relative_dir="${relative_test%/*}"
    IFS='/' read -r -a relative_parts <<< "$relative_dir"
    up_prefix=""
    for _part in "${relative_parts[@]}"; do up_prefix+="../"; done
else
    up_prefix=""
fi

if [[ -n "$up_prefix" ]]; then
    # FileView reads from the local filesystem. In folder-based Quickshell
    # configs, Qt.resolvedUrl() for the generated shell entrypoint may resolve
    # through the qrc resource view, which is importable by QML but not a
    # readable local path for FileView. Rebase FileView paths to the physical
    # staged files while keeping ordinary QML imports resource-relative.
    up_prefix_regex="${up_prefix//./\\.}"
    sed -E \
        -e "s#path: Qt\\.resolvedUrl\\(\"${up_prefix_regex}shell\\.qml\"\\)#path: \"${stage_dir_sed}/project-shell.qml\"#g" \
        -e "s#path: Qt\\.resolvedUrl\\(\"${up_prefix_regex}([^\"]+)\"\\)#path: \"${stage_dir_sed}/\\1\"#g" \
        -e "s#\"${up_prefix}#\"#g" \
        -e 's#"../lib/TestAssertions\.js"#"tests/qml/lib/TestAssertions.js"#g' \
        -e 's#Qt\.resolvedUrl("shell\.qml")#Qt.resolvedUrl("project-shell.qml")#g' \
        "$qml_test" > "$stage_dir/shell.qml"
else
    sed -E \
        -e "s#path: Qt\\.resolvedUrl\\(\"shell\\.qml\"\\)#path: \"${stage_dir_sed}/project-shell.qml\"#g" \
        -e "s#path: Qt\\.resolvedUrl\\(\"([^\"]+)\"\\)#path: \"${stage_dir_sed}/\\1\"#g" \
        -e 's#"../lib/TestAssertions\.js"#"tests/qml/lib/TestAssertions.js"#g' \
        -e 's#Qt\.resolvedUrl("shell\.qml")#Qt.resolvedUrl("project-shell.qml")#g' \
        "$qml_test" > "$stage_dir/shell.qml"
fi

if grep -Eq '^[[:space:]]*import \"\.\./|Qt\.resolvedUrl\(\"\.\./|path: Qt\.resolvedUrl\(' "$stage_dir/shell.qml"; then
    printf 'QML test staging left a path outside its config root: %s\n' "$qml_test" >&2
    exit 1
fi

# Quickshell does not connect QQmlEngine::quit() to its application event loop
# for a headless ShellRoot test config. The QML suite therefore reports a
# result marker and stays alive; this runner observes the marker and asks the
# exact runtime instance to stop through Quickshell IPC (`kill --pid`).
# This avoids Qt.quit()'s "no receivers connected" warning and avoids signaling
# an unrelated Quickshell instance on the same desktop.
"$binary" --no-color -v --path "$stage_dir" >"$log_file" 2>&1 &
runtime_pid=$!
started_at=$SECONDS
runtime_status=0
timed_out=0
result_seen=0
stop_failed=0

while process_running "$runtime_pid"; do
    if grep -Fq 'QML_TEST_RESULT: FAIL' "$log_file" || \
       grep -Fq 'QML_TEST_RESULT: PASS' "$log_file"; then
        result_seen=1
        break
    fi
    if ((SECONDS - started_at >= qml_timeout_seconds)); then
        timed_out=1
        break
    fi
    sleep 0.05
done

if ((result_seen || timed_out)); then
    stop_runtime "$runtime_pid" || stop_failed=1
fi

if wait "$runtime_pid"; then
    runtime_status=0
else
    runtime_status=$?
fi
runtime_pid=""

if ((timed_out)); then
    cat "$log_file" >&2
    printf 'Quickshell QML test timed out after %ss: %s\n' "$qml_timeout_seconds" "$qml_test" >&2
    exit 124
fi

if ((stop_failed)); then
    cat "$log_file" >&2
    printf 'Quickshell did not stop after its QML result marker: %s\n' "$qml_test" >&2
    exit 1
fi

if ((runtime_status != 0)); then
    cat "$log_file" >&2
    printf 'Quickshell QML test process failed (exit %s): %s\n' "$runtime_status" "$qml_test" >&2
    exit "$runtime_status"
fi

if grep -Fq 'QML_TEST_RESULT: FAIL' "$log_file"; then
    cat "$log_file" >&2
    printf 'QML test emitted a failure marker: %s\n' "$qml_test" >&2
    exit 1
fi
if ! grep -Fq 'QML_TEST_RESULT: PASS' "$log_file"; then
    cat "$log_file" >&2
    printf 'Quickshell exited without an explicit PASS marker: %s\n' "$qml_test" >&2
    exit 1
fi

grep -F 'QML_TEST_RESULT: PASS' "$log_file"
